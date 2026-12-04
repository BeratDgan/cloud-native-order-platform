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
# Trivy DB is ~150 MB. Refresh it once with a long timeout; on a slow link
# fall back to the cached copy instead of failing the whole pipeline.
trivy_args=(--scanners vuln --ignore-unfixed --severity HIGH,CRITICAL --exit-code 1)
if ! trivy image --download-db-only --timeout 15m --db-repository ghcr.io/aquasecurity/trivy-db:2,mirror.gcr.io/aquasec/trivy-db:2 --no-progress; then
  echo "Warning: Trivy DB refresh failed; scanning with the cached DB." >&2
fi
trivy_args+=(--skip-db-update)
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
      trivy image "${trivy_args[@]}" "$image"
      continue
    fi
  fi
  docker build --platform "$platform" --tag "$image" "services/$service"
  trivy image "${trivy_args[@]}" "$image"
  if [[ "$mode" == aws ]]; then
    # Yavaş/kopan bağlantıda push yarıda kalabiliyor; katmanlar kaldığı yerden devam eder.
    for attempt in 1 2 3; do
      docker push "$image" && break
      [[ $attempt == 3 ]] && exit 1
      echo "Push başarısız, yeniden deneniyor ($attempt/3)" >&2
      sleep 10
    done
  fi
done
