# Runbook: rebuild the node

**When:** the instance is unreachable, the cluster does not come back after a reboot, or the bootstrap failed.

**Why it is safe:** the node holds no state that is not in Git. Terraform recreates the instance, cloud-init reinstalls K3s and Argo CD, and Argo CD redeploys every application from this repository.

## 1. Look before you rebuild

```bash
aws ec2 describe-instance-status --region eu-west-3 --instance-ids $(cd terraform/envs/dev && terraform output -raw instance_id)
aws ssm start-session --region eu-west-3 --target <instance-id>
sudo tail -n 100 /var/log/k3s-bootstrap.log     # bootstrap output
sudo systemctl status k3s
sudo journalctl -u k3s --since "30 min ago"
```

If K3s is only stopped, `sudo systemctl restart k3s` may be enough.

## 2. Rebuild

```bash
cd terraform/envs/dev
terraform apply -replace=module.k3s_node.aws_instance.node
```

## 3. Check

```bash
make kubeconfig      # the cluster certificates are new
make tunnel          # second terminal
kubectl get nodes
kubectl -n argocd get applications     # all Synced and Healthy
curl -s "$(cd terraform/envs/dev && terraform output -raw app_url)"
```

The public IP changes with the new instance: update anything that points to the old one.

## 4. Afterwards

Note the time from `terraform apply` to the app answering: it is the recovery time of this platform.
