#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."
aws_cli=(aws --profile cloud-native-lab --region eu-north-1 --no-cli-pager)
account=$("${aws_cli[@]}" sts get-caller-identity --query Account --output text)
[[ "$account" == 114989776093 ]]
cidr=$("${aws_cli[@]}" eks describe-cluster --name cloud-native-lab --query 'cluster.resourcesVpcConfig.publicAccessCidrs[0]' --output text)
if [[ -n "${EKS_API_CIDR:-}" ]]; then cidr=$EKS_API_CIDR; fi
[[ "$cidr" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+/32$ ]]
export TF_VAR_api_allowed_cidr="$cidr"
report_dir=$(mktemp -d)
trap 'rm -rf "$report_dir"' EXIT

for unit in network registry; do
  (cd "infra/aws/live/lab/$unit" && terragrunt run -- plan -detailed-exitcode -input=false)
done
(
  cd infra/aws/live/lab/eks
  terragrunt run -- plan -input=false -out="$report_dir/eks.tfplan"
  terragrunt run -- show -json "$report_dir/eks.tfplan" | python3 -c '
import json
import sys
allowed = {
    "aws_s3_bucket.orders_backup",
    "aws_s3_bucket_public_access_block.orders_backup",
    "aws_s3_bucket_server_side_encryption_configuration.orders_backup",
    "aws_s3_bucket_lifecycle_configuration.orders_backup",
    "aws_iam_role.orders_backup",
    "aws_iam_role_policy.orders_backup",
    "aws_eks_pod_identity_association.orders_backup",
}
for resource in json.load(sys.stdin).get("resource_changes", []):
    actions = resource["change"]["actions"]
    if actions in (["no-op"], ["read"]):
        continue
    address = resource["address"]
    if actions == ["create"] and address.removeprefix("module.eks.") in allowed:
        continue
    if actions == ["update"] and address == "module.eks.aws_eks_node_group.lab":
        before = resource["change"]["before"]
        after = resource["change"]["after"]
        changed = {key for key in before.keys() | after.keys() if before.get(key) != after.get(key)}
        if changed == {"scaling_config"} and after["scaling_config"] == [{"desired_size": 1, "min_size": 1, "max_size": 1}]:
            continue
    if actions == ["update"] and address == "module.eks.aws_eks_cluster.lab":
        before = resource["change"]["before"]
        after = resource["change"]["after"]
        if {key for key in before.keys() | after.keys() if before.get(key) != after.get(key)} == {"vpc_config"}:
            if [{k:v for k,v in config.items() if k != "public_access_cidrs"} for config in before["vpc_config"]] == [{k:v for k,v in config.items() if k != "public_access_cidrs"} for config in after["vpc_config"]]:
                continue
    sys.exit(f"Unexpected Terraform operation: {address} {actions}")
'
  terragrunt run -- apply -input=false "$report_dir/eks.tfplan"
)
"${aws_cli[@]}" eks wait nodegroup-active --cluster-name cloud-native-lab --nodegroup-name lab
"${aws_cli[@]}" eks update-kubeconfig --name cloud-native-lab --alias eks-cloud-native-lab
for (( attempt = 0; attempt < 60; attempt++ )); do
  if [[ -n "$(kubectl --context eks-cloud-native-lab get nodes -o name)" ]]; then break; fi
  sleep 5
done
kubectl --context eks-cloud-native-lab wait --for=condition=Ready node --all --timeout=180s
bash ops/aws-demo/runtime.sh
sed 's/BACKUP_BUCKET_PLACEHOLDER/cloud-native-lab-orders-backups-114989776093/' platform/aws-demo/backup.yaml |
  kubectl --context eks-cloud-native-lab -n demo apply -f -
