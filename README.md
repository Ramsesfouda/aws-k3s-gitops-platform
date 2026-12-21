# AWS K3s GitOps Platform

A small but complete production-style platform on AWS: infrastructure in Terraform, a K3s cluster on Graviton, every workload deployed by Argo CD from Git, images promoted by digest, monitoring and alerting built in, and no SSH anywhere.

The goal is the same as on real projects: **deploy, roll back and rebuild quickly, and prove it with measurements.**

> Personal lab, built and run on my own AWS account. It reproduces patterns I use in production, with none of my employers' or clients' code.

## Architecture

```mermaid
flowchart LR
    dev([git push]) --> gh[GitHub]

    subgraph CI [GitHub Actions]
        test[Unit tests] --> build[Buildx multi-arch build]
        build --> scan[Trivy scan<br/>blocks HIGH/CRITICAL]
        scan --> push[Push to GHCR<br/>SBOM + provenance]
        push --> promote[Write image digest<br/>to values-dev.yaml]
    end

    gh --> CI
    promote -->|commit| gh

    subgraph AWS [AWS eu-west-3]
        subgraph VPC
            subgraph EC2 [EC2 t4g.large, arm64]
                argo[Argo CD] --> app[demo-app<br/>2 replicas]
                argo --> mon[Prometheus + Grafana]
                traefik[Traefik ingress] --> app
            end
        end
        ssm[SSM Session Manager]
    end

    argo -->|polls every 30 s| gh
    user([Browser, allowed IP]) -->|HTTP 80| traefik
    admin([Admin]) -->|shell and API tunnel| ssm --> EC2
```

| Layer | Choices |
|---|---|
| Infrastructure | Terraform modules (network, K3s node), S3 remote state with native locking, default tags |
| Compute | One Graviton (arm64) EC2 instance running K3s, encrypted gp3 root volume |
| Access | No SSH key, no port 22, no public Kubernetes API: SSM Session Manager and port forwarding only |
| Instance security | IMDSv2 only with hop limit 1 (pods cannot read the node credentials), least-privilege instance role (SSM only), K3s secrets encryption |
| Delivery | Argo CD app of apps; CI writes the image **digest** to Git, so Git always says exactly what runs |
| Workload | Helm chart: 2 replicas, zero-downtime rolling updates, probes, PodDisruptionBudget, non-root, read-only filesystem, all capabilities dropped |
| Observability | kube-prometheus-stack, a ServiceMonitor for the app, three alert rules that link to runbooks |
| Supply chain | Multi-arch build with Docker Buildx, Trivy gate, SBOM and provenance attestations, Gitleaks, Checkov, tflint, kubeconform, Dependabot |

## Repository layout

```
terraform/
  bootstrap/          S3 bucket for Terraform state (run once)
  modules/network/    VPC, public subnet, locked default security group
  modules/k3s-node/   EC2 + IAM + security group + cloud-init bootstrap
  envs/dev/           the dev environment
gitops/
  apps/               Argo CD applications (app of apps)
  charts/demo-app/    Helm chart of the demo service
app/                  demo service (Python standard library) and its tests
scripts/              kubeconfig over SSM, deploy and rollback timing
docs/adr/             architecture decision records
docs/runbooks/        what to do when something breaks
.github/workflows/    CI: app, terraform, gitops, security
```

## Run it

Requirements: an AWS account, Terraform 1.10 or later, AWS CLI v2 with the Session Manager plugin, kubectl, make.

```bash
# 1. One-time: bucket for Terraform state
cd terraform/bootstrap && terraform init && terraform apply -var state_bucket_name=<unique-name> && cd -

# 2. Configure the dev environment
cp terraform/envs/dev/backend.hcl.example terraform/envs/dev/backend.hcl          # set the bucket name
cp terraform/envs/dev/terraform.tfvars.example terraform/envs/dev/terraform.tfvars  # set your IP

# 3. Create the platform (K3s, Argo CD and the apps come up on their own)
make init apply

# 4. Access the cluster through SSM
make kubeconfig
make tunnel            # in a second terminal
export KUBECONFIG=~/.kube/k3s-gitops-dev.yaml
kubectl get applications -n argocd

# 5. Tear everything down
make destroy
```

The first push to `app/` builds the image and creates the GHCR package. GHCR packages start private: make the `demo-app` package public once (package settings on GitHub) so the cluster can pull it without credentials.

**Cost:** one t4g.large instance with a 30 GiB gp3 volume, billed by the hour. Run `make destroy` after each session.

## Measurements

All figures come from my own runs on this setup, measured with the scripts in `scripts/`.

| What | How it is measured | Result |
|---|---|---|
| Deploy | `make measure`: from the deploy commit on `main` to every pod running the new digest and ready | _to be measured_ |
| Rollback | `make rollback`: `git revert` of the deploy commit, pushed, until every pod runs the previous digest | _to be measured_ |
| Rebuild from scratch | from `terraform apply` to the app answering on its public URL | _to be measured_ |

## Design decisions

- [ADR 0001: K3s on EC2 instead of EKS](docs/adr/0001-k3s-on-ec2.md)
- [ADR 0002: GitOps with Argo CD and promotion by digest](docs/adr/0002-gitops-digest-promotion.md)
- [ADR 0003: No SSH, SSM only](docs/adr/0003-no-ssh-ssm-only.md)

## Runbooks

- [Roll back a bad deployment](docs/runbooks/rollback.md)
- [Rebuild the node](docs/runbooks/node-rebuild.md)

## Known limits

This is a single-node lab, so it trades availability for cost. A production version would add several nodes across availability zones, a load balancer with TLS, VPC flow logs, a private subnet, and identity-based cluster access instead of a static admin kubeconfig. Those trade-offs are written down in the ADRs.
