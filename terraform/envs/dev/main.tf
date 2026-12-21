terraform {
  required_version = ">= 1.10.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  # Bucket name is passed at init time: terraform init -backend-config=backend.hcl
  backend "s3" {
    key          = "envs/dev/terraform.tfstate"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project     = "aws-k3s-gitops-platform"
      Environment = "dev"
      ManagedBy   = "terraform"
    }
  }
}

data "aws_availability_zones" "available" {
  state = "available"
}

module "network" {
  source = "../../modules/network"

  name              = var.name
  availability_zone = data.aws_availability_zones.available.names[0]
}

module "k3s_node" {
  source = "../../modules/k3s-node"

  name               = var.name
  vpc_id             = module.network.vpc_id
  subnet_id          = module.network.public_subnet_id
  instance_type      = var.instance_type
  allowed_http_cidrs = var.allowed_http_cidrs
  k3s_version        = var.k3s_version
  argocd_version     = var.argocd_version
  repo_url           = var.repo_url
  repo_revision      = var.repo_revision
}
