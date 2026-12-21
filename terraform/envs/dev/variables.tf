variable "region" {
  description = "AWS region."
  type        = string
  default     = "eu-west-3"
}

variable "name" {
  description = "Prefix used for every resource of this environment."
  type        = string
  default     = "k3s-gitops-dev"
}

variable "instance_type" {
  description = "Graviton instance type of the K3s node."
  type        = string
  default     = "t4g.large"
}

variable "allowed_http_cidrs" {
  description = "CIDR blocks allowed to reach the demo app on port 80."
  type        = list(string)
}

variable "k3s_version" {
  description = "K3s release."
  type        = string
  default     = "v1.36.7+k3s1"
}

variable "argocd_version" {
  description = "Argo CD release."
  type        = string
  default     = "v3.6.4"
}

variable "repo_url" {
  description = "Git repository that Argo CD watches."
  type        = string
  default     = "https://github.com/Ramsesfouda/aws-k3s-gitops-platform.git"
}

variable "repo_revision" {
  description = "Branch that Argo CD follows."
  type        = string
  default     = "main"
}
