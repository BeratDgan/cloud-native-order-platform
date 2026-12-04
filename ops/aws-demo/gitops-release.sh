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
# Analiz Istio'nun 5xx oranına bakar; trafik yoksa oran 0 görünür. Bu yüzden
# beklerken gateway üzerinden sentetik istek gönder: stable 200, hatalı canary 503.
"${kc[@]}" -n istio-system port-forward svc/istio-ingressgateway 18099:80 >/dev/null 2>&1 &
pf_pid=$!
( while kill -0 "$pf_pid" 2>/dev/null; do
    curl -s -o /dev/null --max-time 2 http://127.0.0.1:18099/rollout-test/fail || true
    sleep 0.2
  done ) &
load_pid=$!
trap 'kill "$load_pid" "$pf_pid" 2>/dev/null || true' EXIT
for ((i=0; i<90; i++)); do
  read -r phase stable current < <("${kc[@]}" -n demo get rollout web-app \
    -o jsonpath='{.status.phase} {.status.stableRS} {.status.currentPodHash}{"\n"}')
  [[ "$phase" == Degraded ]] && break
  # Healthy tek başına yetmez: controller yeni spec'i görmeden önce de Healthy'dir.
  [[ "$phase" == Healthy && "$stable" == "$current" && $i -gt 2 ]] && break
  sleep 5
done
kill "$load_pid" "$pf_pid" 2>/dev/null || true
wait "$load_pid" "$pf_pid" 2>/dev/null || true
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
