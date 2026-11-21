#!/usr/bin/env bash
set -euo pipefail
uri=${1:?Provide the S3 URI emitted by the backup job}
order_id=${2:?Provide the expected order ID}
bucket=cloud-native-lab-orders-backups-114989776093
[[ "$uri" == "s3://$bucket/orders/"*.dump && "$order_id" =~ ^[0-9]+$ ]] || exit 2
k=(kubectl --context eks-cloud-native-lab)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
started=$(date +%s)
aws --profile cloud-native-lab --region eu-north-1 s3 cp "$uri" "$work/orders.dump" --only-show-errors
"${k[@]}" create namespace demo-dr --dry-run=client -o yaml | "${k[@]}" apply -f -
if ! "${k[@]}" -n demo-dr get secret restore-postgres >/dev/null; then
  python3 - <<'PY' | "${k[@]}" -n demo-dr create -f -
import json
import secrets
print(json.dumps({"apiVersion": "v1", "kind": "Secret",
    "metadata": {"name": "restore-postgres"},
    "stringData": {"password": secrets.token_urlsafe(24)}}))
PY
fi
cat <<'YAML' | "${k[@]}" -n demo-dr apply -f -
apiVersion: v1
kind: Pod
metadata:
  name: orders-restore
spec:
  automountServiceAccountToken: false
  containers:
    - name: db
      image: postgres:18-alpine
      env:
        - {name: POSTGRES_DB, value: restored_orders}
        - name: POSTGRES_PASSWORD
          valueFrom:
            secretKeyRef: {name: restore-postgres, key: password}
      readinessProbe:
        exec:
          command: [pg_isready, -h, 127.0.0.1, -d, restored_orders]
      resources:
        requests: {cpu: 100m, memory: 128Mi}
YAML
"${k[@]}" -n demo-dr wait --for=condition=Ready pod/orders-restore --timeout=180s
"${k[@]}" -n demo-dr exec -i orders-restore -- pg_restore -U postgres -d restored_orders --clean --if-exists --no-owner --no-acl --single-transaction --exit-on-error < "$work/orders.dump"
result=$("${k[@]}" -n demo-dr exec orders-restore -- psql -XAt -U postgres -d restored_orders -c "SELECT count(*), count(*) FILTER (WHERE id = $order_id) FROM orders")
[[ "${result#*|}" == 1 ]] || { echo "Expected order $order_id is missing" >&2; exit 1; }
printf 'Restored rows: %s\nVerified order: %s\nRestore elapsed seconds: %s\n' "${result%|*}" "$order_id" "$(($(date +%s) - started))"
