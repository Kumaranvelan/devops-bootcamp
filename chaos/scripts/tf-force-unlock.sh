#!/bin/bash
# tf-force-unlock.sh — safely release a stale Terraform state lock
# Usage: bash tf-force-unlock.sh <terraform-dir>
set -euo pipefail
TF_DIR="${1:?Usage: $0 <terraform-dir>}"

echo "=== Terraform State Lock Release ==="
echo "Directory: $TF_DIR"
echo ""
echo "CONFIRM before proceeding:"
echo "  1. No terraform apply is running in CI/CD right now"
echo "  2. No teammate is running terraform apply locally"
echo ""
read -p "Confirmed — no active apply running? (yes/no): " CONFIRM
[[ "$CONFIRM" != "yes" ]] && { echo "Aborted."; exit 1; }

cd "$TF_DIR"
read -p "Paste the Lock ID from the error message: " LOCK_ID
[[ -z "$LOCK_ID" ]] && { echo "No Lock ID provided."; exit 1; }

echo "Unlocking $LOCK_ID..."
terraform force-unlock -force "$LOCK_ID"

echo ""
echo "Running terraform plan to check for drift after unlock..."
terraform plan -out=tfplan-post-unlock

echo ""
echo "Review the plan above. To apply: terraform apply tfplan-post-unlock"
