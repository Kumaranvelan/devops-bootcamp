#!/bin/bash
# ecr-cleanup.sh — delete untagged ECR images to prevent node disk pressure
set -euo pipefail
REGION="${AWS_REGION:-ap-south-1}"
PROJECT="${PROJECT:-foodapp}"
SERVICES=("user-service" "order-service" "notification-service")
SLACK="${SLACK_WEBHOOK:-}"
total=0

for SVC in "${SERVICES[@]}"; do
  REPO="${PROJECT}/${SVC}"
  DIGESTS=$(aws ecr list-images --repository-name "$REPO" --region "$REGION" \
    --filter tagStatus=UNTAGGED --query 'imageIds[*]' --output json 2>/dev/null || echo "[]")
  COUNT=$(echo "$DIGESTS" | python3 -c "import sys,json;print(len(json.load(sys.stdin)))")
  if [[ "$COUNT" -gt 0 ]]; then
    aws ecr batch-delete-image --repository-name "$REPO" --region "$REGION" \
      --image-ids "$DIGESTS" >/dev/null
    echo "Deleted $COUNT untagged from $REPO"
    total=$((total+COUNT))
  fi
done

msg=":broom: ECR cleanup: deleted $total untagged images."
echo "$msg"
[[ -n "$SLACK" ]] && curl -s -X POST "$SLACK" -H 'Content-type:application/json' \
  --data "{\"text\":\"$msg\"}" >/dev/null
