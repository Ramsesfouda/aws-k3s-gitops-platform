# Single K3s server on an arm64 (Graviton) EC2 instance.
# - No SSH key and no port 22: shell and Kubernetes API access go through SSM Session Manager.
# - IMDSv2 only, with a hop limit of 1 so pods cannot reach the instance credentials.
# - Encrypted root volume.

data "aws_ami" "ubuntu_arm64" {
  most_recent = true
  owners      = ["099720109477"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-arm64-server-*"]
  }

  filter {
    name   = "architecture"
    values = ["arm64"]
  }
}

data "aws_iam_policy_document" "assume_ec2" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "node" {
  name               = "${var.name}-node"
  assume_role_policy = data.aws_iam_policy_document.assume_ec2.json
}

# The only permission the node gets: being reachable through SSM.
resource "aws_iam_role_policy_attachment" "ssm" {
  role       = aws_iam_role.node.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "node" {
  name = "${var.name}-node"
  role = aws_iam_role.node.name
}

resource "aws_security_group" "node" {
  #checkov:skip=CKV_AWS_382:The node pulls packages, container images and talks to SSM over the internet.
  name_prefix = "${var.name}-node-"
  description = "K3s node: HTTP from allowed CIDRs only, no SSH, no public API"
  vpc_id      = var.vpc_id

  ingress {
    description = "HTTP to the Traefik ingress"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = var.allowed_http_cidrs
  }

  egress {
    description = "Outbound for packages, container images and AWS APIs"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  lifecycle {
    create_before_destroy = true
  }

  tags = {
    Name = "${var.name}-node"
  }
}

resource "aws_instance" "node" {
  #checkov:skip=CKV_AWS_126:Detailed monitoring is billed; Prometheus inside the cluster covers the lab.
  ami                    = data.aws_ami.ubuntu_arm64.id
  instance_type          = var.instance_type
  subnet_id              = var.subnet_id
  vpc_security_group_ids = [aws_security_group.node.id]
  iam_instance_profile   = aws_iam_instance_profile.node.name
  ebs_optimized          = true

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  root_block_device {
    volume_type           = "gp3"
    volume_size           = var.root_volume_size_gb
    encrypted             = true
    delete_on_termination = true
  }

  user_data = templatefile("${path.module}/user_data.sh.tftpl", {
    k3s_version    = var.k3s_version
    argocd_version = var.argocd_version
    repo_url       = var.repo_url
    repo_revision  = var.repo_revision
  })

  user_data_replace_on_change = true

  tags = {
    Name = "${var.name}-node"
  }
}
