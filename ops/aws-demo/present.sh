#!/usr/bin/env bash
set -euo pipefail
aws_cli=(aws --profile cloud-native-lab --region eu-north-1 --no-cli-pager)
k=(kubectl --context eks-cloud-native-lab -n demo)
group=(--cluster-name cloud-native-lab --nodegroup-name lab)
desired=$("${aws_cli[@]}" eks describe-nodegroup "${group[@]}" --query nodegroup.scalingConfig.desiredSize --output text)
if [[ "$desired" == 0 ]]; then
  "${aws_cli[@]}" eks update-nodegroup-config "${group[@]}" --scaling-config minSize=1,maxSize=1,desiredSize=1 --query update.status --output text
  "${aws_cli[@]}" eks wait nodegroup-active "${group[@]}"
fi
for (( attempt=0; attempt<60; attempt++ )); do
  if [[ -n "$(kubectl --context eks-cloud-native-lab get nodes -o name --request-timeout=10s)" ]]; then break; fi
  sleep 5
done
kubectl --context eks-cloud-native-lab wait --for=condition=Ready node --all --timeout=180s
"${k[@]}" rollout status deployment/keycloak --timeout=5m
"${k[@]}" rollout status deployment/web-app --timeout=5m
"${k[@]}" port-forward svc/keycloak 8081:8080 &
keycloak_pid=$!
trap 'kill "$keycloak_pid" 2>/dev/null || true' EXIT
echo 'Open http://localhost:3000 after both forwards start.'
"${k[@]}" port-forward svc/web-app 3000:3000
