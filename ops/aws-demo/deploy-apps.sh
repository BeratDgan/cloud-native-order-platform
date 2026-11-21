#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."
sha=${1:?Provide the built Git SHA}
registry=114989776093.dkr.ecr.eu-north-1.amazonaws.com
h=(helm --kube-context eks-cloud-native-lab -n demo)
for service in user-service order-service web-app; do
  case "$service" in
    user-service) args=(--set-string "userService.image.repository=$registry/$service" --set-string "userService.image.tag=$sha") ;;
    order-service)
      args=(--set-string "orderService.image.repository=$registry/$service"
        --set-json "orderService.versions=[{\"name\":\"v1\",\"tag\":\"$sha\",\"replicaCount\":1}]") ;;
    web-app) args=(--set-string "webApp.image.repository=$registry/$service" --set-string "webApp.image.tag=$sha") ;;
  esac
  "${h[@]}" upgrade --install "$service" "helm/$service" -f "helm/$service/values-eks.yaml" "${args[@]}" --wait --timeout 5m
done
kubectl --context eks-cloud-native-lab -n demo get deployment,statefulset,pvc
kubectl --context eks-cloud-native-lab -n demo exec deployment/web-app -- node -e '
  fetch("http://order-service:8080/readyz").then(async (r) => {
    const body = await r.json();
    if (!r.ok || body.storage !== "postgres") throw new Error("PostgreSQL readiness check failed");
    console.log(JSON.stringify(body));
  }).catch((error) => { console.error(error.message); process.exitCode = 1; });'
