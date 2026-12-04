#!/usr/bin/env bash
# Bir kez çalışır: Argo CD'yi kurar ve kontrolü Git'e devreder.
# Bundan sonra Istio, Prometheus/Grafana, Loki/Alloy, Kyverno, Argo Rollouts,
# VPA, ağ politikaları ve uygulamalar argocd/eks/ altındaki tanımlardan gelir.
set -euo pipefail
cd "$(dirname "$0")/../.."
kc=(kubectl --context eks-cloud-native-lab)
h=(helm --kube-context eks-cloud-native-lab)

# Grafana yönetici şifresi Git'e girmez; yoksa rastgele üretilir.
"${kc[@]}" create namespace monitoring --dry-run=client -o yaml | "${kc[@]}" apply -f -
if ! "${kc[@]}" -n monitoring get secret grafana-admin >/dev/null 2>&1; then
  "${kc[@]}" -n monitoring create secret generic grafana-admin \
    --from-literal=admin-user=admin \
    --from-literal=admin-password="$(python3 -c 'import secrets; print(secrets.token_urlsafe(18))')"
fi

# Daha önce 'helm upgrade' ile kurulan uygulamaları Argo CD sahiplenir.
# Kaynaklar silinmez; yalnızca Helm'in sürüm kayıtları kaldırılır.
for release in user-service order-service web-app postgresql; do
  "${kc[@]}" -n demo delete secret -l "owner=helm,name=$release" --ignore-not-found
done

"${h[@]}" upgrade --install argocd argo-cd --repo https://argoproj.github.io/argo-helm \
  --version 10.20.4 -n argocd --create-namespace -f platform/argocd/values-eks.yaml --wait --timeout 10m
"${kc[@]}" apply -f argocd/eks/project.yaml -f argocd/eks/root.yaml
echo "Argo CD kuruldu. İlerleme: kubectl --context eks-cloud-native-lab -n argocd get applications"
