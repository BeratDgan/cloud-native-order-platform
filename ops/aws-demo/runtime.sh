#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."
k=(kubectl --context eks-cloud-native-lab -n demo)
h=(helm --kube-context eks-cloud-native-lab -n demo)
"${k[@]}" wait --for=condition=Ready externalsecret/postgres-credentials --timeout=120s
"${k[@]}" apply -f platform/aws-demo/storageclass.yaml
"${h[@]}" upgrade --install postgresql helm/postgresql -f helm/postgresql/values-eks.yaml --wait --timeout 6m

if ! "${k[@]}" get secret orders-identity >/dev/null; then
  python3 - <<'PY' | "${k[@]}" create -f -
import json
import secrets
print(json.dumps({
    "apiVersion": "v1", "kind": "Secret", "metadata": {"name": "orders-identity"},
    "stringData": {key: secrets.token_urlsafe(24) for key in (
        "KC_DB_PASSWORD", "DEMO_WRITER_PASSWORD", "DEMO_READER_PASSWORD"
    )}
}))
PY
fi

# Pass the generated password through stdin, without logging it or using argv.
{
  printf 'KC_DB_PASSWORD='
  "${k[@]}" get secret orders-identity -o jsonpath='{.data.KC_DB_PASSWORD}' | base64 -d
  printf '%s\n' '' 'export KC_DB_PASSWORD' "PGPASSWORD=\"\$POSTGRES_PASSWORD\" psql -X -U \"\$POSTGRES_USER\" -d postgres <<'SQL'"
  cat platform/aws-demo/init-keycloak.sql
  printf '\nSQL\n'
} | "${k[@]}" exec -i postgresql-0 -- sh -e

"${k[@]}" create configmap orders-realm --from-file=platform/aws-demo/orders-realm.json --dry-run=client -o yaml | "${k[@]}" apply -f -
"${k[@]}" apply -f platform/aws-demo/kafka.yaml -f platform/aws-demo/keycloak.yaml
"${k[@]}" rollout status statefulset/kafka --timeout=6m
"${k[@]}" exec kafka-0 -- /opt/kafka/bin/kafka-topics.sh --bootstrap-server localhost:9092 --create --if-not-exists --topic orders.created --partitions 1 --replication-factor 1
"${k[@]}" rollout status deployment/keycloak --timeout=6m
