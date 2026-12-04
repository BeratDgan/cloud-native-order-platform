#!/usr/bin/env bash
# Worker sayısını yönetir. Free plan kredisini korumak için çalışmadığın zaman
# 'down' ile node'ları kapat; EKS kontrol düzlemi yine de saatlik ücret yazar.
#   bash ops/aws-demo/nodes.sh status
#   bash ops/aws-demo/nodes.sh up     # 2 worker: tüm platform + demo
#   bash ops/aws-demo/nodes.sh one    # 1 worker: sadece hafif kontrol
#   bash ops/aws-demo/nodes.sh down   # 0 worker: bekleme modu
set -euo pipefail
aws_cli=(aws --profile cloud-native-lab --region eu-north-1 --no-cli-pager)
group=(--cluster-name cloud-native-lab --nodegroup-name lab-1a)
case "${1:-status}" in
  up) count=2 ;;
  one) count=1 ;;
  down) count=0 ;;
  status)
    "${aws_cli[@]}" eks describe-nodegroup "${group[@]}" \
      --query 'nodegroup.{status:status,desired:scalingConfig.desiredSize,type:instanceTypes[0]}' --output table
    aws --profile cloud-native-lab --region us-east-1 --no-cli-pager freetier get-account-plan-state \
      --query '{plan:accountPlanType,kalan_kredi_usd:accountPlanRemainingCredits.amount,bitis:accountPlanExpirationDate}' --output table
    exit ;;
  *) echo "Kullanım: nodes.sh status|up|one|down" >&2; exit 2 ;;
esac
"${aws_cli[@]}" eks update-nodegroup-config "${group[@]}" \
  --scaling-config "minSize=0,maxSize=2,desiredSize=$count" --query update.status --output text
"${aws_cli[@]}" eks wait nodegroup-active "${group[@]}"
if [[ "$count" -gt 0 ]]; then
  for ((i=0; i<60; i++)); do
    ready=$(kubectl --context eks-cloud-native-lab get nodes --no-headers 2>/dev/null | grep -c ' Ready' || true)
    [[ "$ready" -ge "$count" ]] && break
    sleep 5
  done
  kubectl --context eks-cloud-native-lab get nodes -L topology.kubernetes.io/zone
fi
