variable "name" {
  description = "Prefix used to name and tag the node resources."
  type        = string
}

variable "vpc_id" {
  description = "VPC in which the node runs."
  type        = string
}

variable "subnet_id" {
  description = "Public subnet in which the node runs."
  type        = string
}

variable "instance_type" {
  description = "Graviton (arm64) instance type. K3s, Argo CD and the monitoring stack need about 8 GiB of memory."
  type        = string
  default     = "t4g.large"

  validation {
    condition     = can(regex("^(t4g|m7g|m8g|c7g|c8g|r7g|r8g)\\.", var.instance_type))
    error_message = "Use a Graviton (arm64) instance type: the AMI and container images are arm64."
  }
}

variable "root_volume_size_gb" {
  description = "Size of the encrypted root volume, in GiB."
  type        = number
  default     = 30
}

variable "allowed_http_cidrs" {
  description = "CIDR blocks allowed to reach the demo app on port 80 (for example your own IP as x.x.x.x/32)."
  type        = list(string)

  validation {
    condition     = length(var.allowed_http_cidrs) > 0 && alltrue([for c in var.allowed_http_cidrs : can(cidrhost(c, 0))])
    error_message = "Provide at least one valid CIDR block."
  }
}

variable "k3s_version" {
  description = "K3s release installed on the node."
  type        = string
}

variable "argocd_version" {
  description = "Argo CD release installed on the node."
  type        = string
}

variable "repo_url" {
  description = "Git repository that Argo CD watches."
  type        = string
}

variable "repo_revision" {
  description = "Branch or tag that Argo CD follows."
  type        = string
  default     = "main"
}
