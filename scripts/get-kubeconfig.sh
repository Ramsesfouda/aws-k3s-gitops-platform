#!/usr/bin/env bash
# Fetch the K3s kubeconfig through SSM (no SSH) and save it locally with 0600 permissions.
# The API stays private: use it through the SSM tunnel (make tunnel), on localhost:6443.
#
# Lab trade-off: the kubeconfig goes through SSM command output. In production, use
# short-lived, identity-based access instead of a static admin kubeconfig.
set -euo pipefail

cd "$(dirname "$0")/../terraform/envs/dev"
region="${AWS_REGION:-eu-west-3}"
instance_id="$(terraform output -raw instance_id)"
out="${KUBECONFIG_OUT:-$HOME/.kube/k3s-gitops-dev.yaml}"

command_id="$(aws ssm send-command \
  --region "$region" \
  --instance-ids "$instance_id" \
  --document-name AWS-RunShellScript \
  --parameters 'commands=["cat /etc/rancher/k3s/k3s.yaml"]' \
  --query Command.CommandId --output text)"

aws ssm wait command-executed --region "$region" --command-id "$command_id" --instance-id "$instance_id"

mkdir -p "$(dirname "$out")"
umask 077
aws ssm get-command-invocation \
  --region "$region" \
  --command-id "$command_id" \
  --instance-id "$instance_id" \
  --query StandardOutputContent --output text > "$out"

echo "Kubeconfig saved to $out"
echo "1. In another terminal: make tunnel"
echo "2. Here: export KUBECONFIG=$out && kubectl get nodes"
