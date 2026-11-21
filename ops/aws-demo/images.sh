#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."
mode=${1:-local}
sha=${2:-$(git rev-parse HEAD)}
registry=114989776093.dkr.ecr.eu-north-1.amazonaws.com
aws_cli=(aws --profile cloud-native-lab --region eu-north-1 --no-cli-pager)
if [[ "$mode" == aws ]]; then
  "${aws_cli[@]}" ecr get-login-password | docker login --username AWS --password-stdin "$registry"
elif [[ "$mode" != local ]]; then
  exit 2
fi
for service in user-service order-service web-app; do
  case "$mode" in
    aws)
      image="$registry/$service:$sha"
      platform=linux/amd64
      ;;
    local)
      image="order-lab/$service:demo"
      platform="linux/$(docker version --format '{{.Server.Arch}}')"
      ;;
  esac
  if [[ "$mode" == aws ]]; then
    existing=$("${aws_cli[@]}" ecr batch-get-image --repository-name "$service" --image-ids "imageTag=$sha" --query 'images[0].imageId.imageDigest' --output text)
    if [[ "$existing" != None && -n "$existing" ]]; then
      docker pull --platform "$platform" "$image"
      trivy image --scanners vuln --ignore-unfixed --severity HIGH,CRITICAL --exit-code 1 "$image"
      continue
    fi
  fi
  docker build --platform "$platform" --tag "$image" "services/$service"
  trivy image --scanners vuln --ignore-unfixed --severity HIGH,CRITICAL --exit-code 1 "$image"
  if [[ "$mode" == aws ]]; then docker push "$image"; fi
done
