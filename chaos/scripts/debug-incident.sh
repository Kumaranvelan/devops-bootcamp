#!/bin/bash
# debug-incident.sh — fast diagnostic for any deployment issue
# Usage: bash debug-incident.sh <namespace> <deployment>
# Example: bash debug-incident.sh foodapp order-service
set -euo pipefail
NS="${1:-foodapp}"; DEP="${2:?Usage: $0 <namespace> <deployment>}"
H="\033[1;34m"; W="\033[1;33m"; G="\033[1;32m"; R="\033[0m"

h() { echo -e "\n${H}===> $*${R}"; }
h "DEPLOYMENT STATUS"
kubectl rollout status deployment/"$DEP" -n "$NS" --timeout=10s 2>/dev/null || echo "Rollout not complete"
kubectl get deployment "$DEP" -n "$NS"

h "POD STATUS"
kubectl get pods -n "$NS" -l app="$DEP" -o wide

h "EVENTS — last 20 (check for CrashLoopBackOff / OOMKilled / Evicted / ImagePullBackOff)"
kubectl get events -n "$NS" --sort-by=.lastTimestamp | tail -20

h "LOGS FROM FAILING POD (--previous)"
FAIL=$(kubectl get pods -n "$NS" -l app="$DEP" --field-selector=status.phase!=Running \
  -o jsonpath='{.items[0].metadata.name}' 2>/dev/null || true)
if [[ -n "$FAIL" ]]; then
  echo -e "${W}Failing pod: $FAIL${R}"
  kubectl logs "$FAIL" -n "$NS" --previous --tail=50 2>/dev/null || \
    kubectl logs "$FAIL" -n "$NS" --tail=50
else
  echo -e "${G}No failing pods found${R}"
fi

h "RESOURCE USAGE"
kubectl top pods -n "$NS" -l app="$DEP" 2>/dev/null || echo "metrics-server not available"

h "HPA"
kubectl get hpa -n "$NS" 2>/dev/null || echo "No HPA"

echo -e "\n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Rollback: kubectl rollout undo deployment/$DEP -n $NS"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
