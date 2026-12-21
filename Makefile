TF_DEV := terraform/envs/dev
REGION ?= eu-west-3

.PHONY: help bootstrap init plan apply destroy kubeconfig tunnel grafana measure rollback fmt test

help: ## List the available targets
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  %-12s %s\n", $$1, $$2}'

bootstrap: ## One-time: create the S3 bucket for Terraform state
	cd terraform/bootstrap && terraform init && terraform apply

init: ## Init the dev environment with the S3 backend
	cd $(TF_DEV) && terraform init -backend-config=backend.hcl

plan: ## Show what Terraform would change
	cd $(TF_DEV) && terraform plan

apply: ## Create or update the dev environment
	cd $(TF_DEV) && terraform apply

destroy: ## Delete the dev environment (stops the AWS bill)
	cd $(TF_DEV) && terraform destroy

kubeconfig: ## Fetch the kubeconfig through SSM
	./scripts/get-kubeconfig.sh

tunnel: ## Forward the Kubernetes API to localhost:6443 through SSM
	aws ssm start-session --region $(REGION) \
	  --target $$(cd $(TF_DEV) && terraform output -raw instance_id) \
	  --document-name AWS-StartPortForwardingSession \
	  --parameters portNumber=6443,localPortNumber=6443

grafana: ## Open Grafana on http://localhost:3000 (needs the tunnel)
	kubectl -n monitoring port-forward svc/monitoring-grafana 3000:80

measure: ## Time the last deployment, from Git commit to pods ready
	./scripts/measure-deploy.sh

rollback: ## Revert the last deployment in Git and time the rollback
	./scripts/rollback.sh

fmt: ## Format Terraform code
	terraform fmt -recursive terraform

test: ## Run the app unit tests
	cd app && python3 -m unittest -v
