#!/usr/bin/env bash
# Jenkins'in son adımı: yeni image etiketini Git'e yazar, Argo CD'nin
# uygulamasını bekler ve canlı sistemde smoke test yapar.
#   bash ops/aws-demo/gitops-release.sh <git-sha> [true|false]
# İkinci argüman true ise web-app canary'si bilerek hatalı açılır
# (/rollout-test/fail 503 döner) ve Argo Rollouts analizi sürümü geri alır.
set -euo pipefail
cd "$(dirname "$0")/../.."
sha=${1:?Build edilen Git SHA gerekli}
simulate_failure=${2:-false}
branch=${GITOPS_BRANCH:-feat/eks-platform}
push_url=${GITOPS_PUSH_URL:-git@github.com:BeratDgan/cloud-native-order-platform.git}
kc=(kubectl --context eks-cloud-native-lab)

git fetch --quiet "$push_url" "$branch"
git checkout --quiet -B gitops-release FETCH_HEAD

yq -i ".userService.image.tag = \"$sha\"" helm/user-service/values-eks.yaml
yq -i "(.orderService.versions[] | .tag) = \"$sha\"" helm/order-service/values-eks.yaml
yq -i ".webApp.image.tag = \"$sha\" | .webApp.rollout.revision = \"$sha-$simulate_failure\" | .webApp.rollout.simulateFailure = $simulate_failure" helm/web-app/values-eks.yaml

if git diff --quiet -- helm; then
  echo "Git zaten $sha sürümünü istiyor; commit gerekmiyor."
else
  git add helm/*/values-eks.yaml
  git -c user.name="Jenkins (lab)" -c user.email="jenkins@lab.invalid" \
    commit --quiet -m "deploy(eks): ${sha:0:7}$([[ $simulate_failure == true ]] && echo ' (canary hata testi)')"
  git push --quiet "$push_url" "HEAD:$branch"
fi
target=$(git rev-parse HEAD)
echo "GitOps commit: $target"

# Argo CD 3 dakikada bir yoklar; beklememek için hemen yenilemesini iste.
for app in eks-root user-service order-service web-app; do
  "${kc[@]}" -n argocd annotate application "$app" argocd.argoproj.io/refresh=hard --overwrite >/dev/null
done
for app in user-service order-service web-app; do
  for ((i=0; i<60; i++)); do
    rev=$("${kc[@]}" -n argocd get application "$app" -o jsonpath='{.status.sync.revision}')
    sync=$("${kc[@]}" -n argocd get application "$app" -o jsonpath='{.status.sync.status}')
    [[ "$rev" == "$target" && "$sync" == Synced ]] && break
    sleep 5
  done
  echo "$app: sync=$sync revision=${rev:0:7}"
  [[ "$rev" == "$target" ]] || { echo "$app Git sürümüne ulaşmadı" >&2; exit 1; }
done

"${kc[@]}" -n demo rollout status deployment/user-service --timeout=5m
"${kc[@]}" -n demo rollout status deployment/order-service-v1 --timeout=5m
"${kc[@]}" -n demo rollout status deployment/order-service-v2 --timeout=5m

# web-app bir Argo Rollout: canary adımları ve Prometheus analizi bitene kadar bekle.
for ((i=0; i<90; i++)); do
  phase=$("${kc[@]}" -n demo get rollout web-app -o jsonpath='{.status.phase}')
  [[ "$phase" == Healthy || "$phase" == Degraded ]] && break
  sleep 5
done
echo "web-app rollout: $phase"
if [[ "$phase" != Healthy ]]; then
  "${kc[@]}" -n demo get rollout web-app -o jsonpath='{.status.message}{"\n"}'
  if [[ "$simulate_failure" == true ]]; then
    echo "Beklenen sonuç: hatalı canary analizde durduruldu, trafik stable sürümde kaldı."
    exit 0
  fi
  exit 1
fi

# NetworkPolicy order-service'e yalnızca web-app ve gateway'den izin verir;
# kontrol de gerçek istemci olan web-app pod'undan yapılır.
web_pod=$("${kc[@]}" -n demo get pod -l app=web-app --field-selector=status.phase=Running -o name | head -1)
"${kc[@]}" -n demo exec "$web_pod" -c web-app -- node -e '
  fetch("http://order-service:8080/readyz").then(async (r) => {
    const body = await r.json();
    if (!r.ok || body.storage !== "postgres") throw new Error("PostgreSQL readiness check failed");
    console.log(JSON.stringify(body));
  }).catch((e) => { console.error(e.message); process.exitCode = 1; });'
