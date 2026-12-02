#!/usr/bin/env bash
set -euo pipefail

CLAIM_NAME="${1:-demo-autoheal-claim}"

echo "=== 1. Sata voalohany ==="
kubectl get bucketclaim "$CLAIM_NAME" -o jsonpath='{.metadata.labels.environment}{"\n"}'

echo "=== 2. Fanaovana dérive ivelan'ny GitHub ==="
kubectl label bucketclaim "$CLAIM_NAME" environment=hacked-manual --overwrite
kubectl get bucketclaim "$CLAIM_NAME" -o jsonpath='{.metadata.labels.environment}{"\n"}'

echo "=== 3. Fiandrasana ny selfHeal ArgoCD (30s) ==="
sleep 30
kubectl get bucketclaim "$CLAIM_NAME" -o jsonpath='{.metadata.labels.environment}{"\n"}'

echo "=== 4. Fanamarinana BC -> XB ==="
kubectl get bucketclaim
kubectl get xbucket
