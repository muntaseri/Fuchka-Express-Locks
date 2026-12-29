data "aws_availability_zones" "available" {
  #checkov:skip=CKV_AWS_394:Select currently available zones for the configured region instead of hard-coding region-specific zone names.
  state = "available"
}

resource "aws_vpc" "eks" {
  #checkov:skip=CKV2_AWS_11:VPC flow logs incur metered ingestion and are outside this temporary course lab.
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name        = "${var.cluster_name}-vpc"
    Owner       = "muntaseri"
    Project     = "Fuchka Express Cloud Native"
    Environment = "lab"
  }
}

resource "aws_default_security_group" "default" {
  vpc_id  = aws_vpc.eks.id
  ingress = []
  egress  = []

  tags = {
    Name  = "${var.cluster_name}-default"
    Owner = "muntaseri"
  }
}

resource "aws_internet_gateway" "eks" {
  vpc_id = aws_vpc.eks.id

  tags = {
    Name  = "${var.cluster_name}-igw"
    Owner = "muntaseri"
  }
}

resource "aws_subnet" "public" {
  #checkov:skip=CKV_AWS_130:EKS worker nodes use public subnets without NAT gateways in this lab; the cluster security groups still control inbound traffic.
  count = 2

  vpc_id                  = aws_vpc.eks.id
  cidr_block              = cidrsubnet(aws_vpc.eks.cidr_block, 8, count.index)
  availability_zone       = data.aws_availability_zones.available.names[count.index]
  map_public_ip_on_launch = true

  tags = {
    Name                                        = "${var.cluster_name}-public-${data.aws_availability_zones.available.names[count.index]}"
    Owner                                       = "muntaseri"
    "kubernetes.io/cluster/${var.cluster_name}" = "owned"
    "kubernetes.io/role/elb"                    = "1"
  }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.eks.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.eks.id
  }

  tags = {
    Name  = "${var.cluster_name}-public"
    Owner = "muntaseri"
  }
}

resource "aws_route_table_association" "public" {
  count = 2

  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

module "eks" {
  #checkov:skip=CKV_TF_1:This is a Terraform Registry module pinned to a version constraint, not a VCS source.
  #checkov:skip=CKV_AWS_38:Public EKS API access remains open for this remote lab by explicit choice; restrict this before any production use.
  #checkov:skip=CKV_AWS_39:Remote lab administration requires the public EKS endpoint; this is not a production access model.
  #checkov:skip=CKV_AWS_58:No customer-managed KMS key is provisioned for this cost-limited lab; do not store production secrets in this cluster.
  #checkov:skip=CKV_AWS_338:Seven-day EKS control-plane log retention limits storage cost for this temporary lab.
  #checkov:skip=CKV2_AWS_5:EKS module-generated node security groups are attached by the module; static external-module analysis does not resolve the relationship.
  source  = "terraform-aws-modules/eks/aws"
  version = "~> 21.31.0"

  name               = var.cluster_name
  kubernetes_version = var.kubernetes_version
  enabled_log_types = [
    "api",
    "audit",
    "authenticator",
    "controllerManager",
    "scheduler",
  ]
  cloudwatch_log_group_retention_in_days = 7
  vpc_id                                 = aws_vpc.eks.id
  subnet_ids = [
    for association in aws_route_table_association.public : association.subnet_id
  ]

  endpoint_private_access      = true
  endpoint_public_access       = true
  endpoint_public_access_cidrs = var.endpoint_public_access_cidrs

  enable_cluster_creator_admin_permissions = true

  addons = {
    coredns = {
      most_recent = true
    }
    eks-pod-identity-agent = {
      before_compute = true
      most_recent    = true
    }
    kube-proxy = {
      most_recent = true
    }
    vpc-cni = {
      before_compute = true
      most_recent    = true
    }
  }

  eks_managed_node_groups = {
    main = {
      name           = "eks-nodes"
      ami_type       = "AL2023_x86_64_STANDARD"
      instance_types = [var.node_instance_type]
      min_size       = 3
      max_size       = 3
      desired_size   = 3
    }
  }

  tags = {
    Owner       = "muntaseri"
    Project     = "Fuchka Express Cloud Native"
    Environment = "lab"
  }
}

data "aws_iam_policy_document" "ebs_csi_assume_role" {
  statement {
    actions = ["sts:AssumeRole", "sts:TagSession"]

    principals {
      type        = "Service"
      identifiers = ["pods.eks.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/eks-cluster-name"
      values   = [var.cluster_name]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/kubernetes-namespace"
      values   = ["kube-system"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/kubernetes-service-account"
      values   = ["ebs-csi-controller-sa"]
    }
  }
}

resource "aws_iam_role" "ebs_csi_driver" {
  name               = "${var.cluster_name}-ebs-csi-driver"
  assume_role_policy = data.aws_iam_policy_document.ebs_csi_assume_role.json
}

resource "aws_iam_role_policy_attachment" "ebs_csi_driver" {
  role       = aws_iam_role.ebs_csi_driver.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonEBSCSIDriverPolicy"
}

resource "aws_eks_pod_identity_association" "ebs_csi_driver" {
  cluster_name    = module.eks.cluster_name
  namespace       = "kube-system"
  role_arn        = aws_iam_role.ebs_csi_driver.arn
  service_account = "ebs-csi-controller-sa"
}

resource "aws_eks_addon" "ebs_csi_driver" {
  cluster_name = module.eks.cluster_name
  addon_name   = "aws-ebs-csi-driver"

  resolve_conflicts_on_update = "PRESERVE"

  depends_on = [
    aws_eks_pod_identity_association.ebs_csi_driver,
    aws_iam_role_policy_attachment.ebs_csi_driver,
  ]
}
