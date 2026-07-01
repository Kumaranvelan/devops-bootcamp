#!/bin/bash
# disk-cleanup.sh — run on EKS nodes to prevent/recover from disk pressure evictions
set -euo pipefail
SLACK="${SLACK_WEBHOOK:-}"
log() { echo "[$(date '+%H:%M:%S')] $*"; }
notify() { [[ -n "$SLACK" ]] && curl -s -X POST "$SLACK" -H 'Content-type:application/json' --data "{\"text\":\"$1\"}" >/dev/null; }

log "Starting disk cleanup across all nodes..."
NODES=$(kubectl get nodes -o jsonpath='{.items[*].metadata.name}')
for NODE in $NODES; do
  log "Cleaning $NODE..."
  kubectl debug node/"$NODE" --image=alpine --quiet -- \
    chroot /host sh -c "
      echo 'Before:'; df -h / | tail -1
      docker image prune -f 2>/dev/null || true
      find /var/log/containers -name '*.log' -mtime +3 -delete 2>/dev/null || true
      journalctl --vacuum-size=100M 2>/dev/null || true
      rm -f /tmp/chaos-fill 2>/dev/null || true
      echo 'After:'; df -h / | tail -1
    " 2>/dev/null || log "Warning: could not clean $NODE"
done
msg=":broom: Disk cleanup done. Check Grafana node disk panel."
log "$msg"; notify "$msg"
