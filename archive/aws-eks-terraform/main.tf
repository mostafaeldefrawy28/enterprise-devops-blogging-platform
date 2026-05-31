terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region  = var.aws_region
  profile = var.aws_profile
}

resource "aws_vpc" "mostafa_mansor_eldefrawy_vpc" {
  cidr_block = "10.0.0.0/16"

  tags = {
    Name = "mostafa-mansor-eldefrawy-vpc"
  }
}

resource "aws_subnet" "mostafa_mansor_eldefrawy_subnet" {
  count                   = 2
  vpc_id                  = aws_vpc.mostafa_mansor_eldefrawy_vpc.id
  cidr_block              = cidrsubnet(aws_vpc.mostafa_mansor_eldefrawy_vpc.cidr_block, 8, count.index)
  availability_zone       = element(["ap-southeast-1a", "ap-southeast-1b"], count.index)
  map_public_ip_on_launch = true

  tags = {
    Name = "mostafa-mansor-eldefrawy-subnet-${count.index}"
  }
}

resource "aws_internet_gateway" "mostafa_mansor_eldefrawy_igw" {
  vpc_id = aws_vpc.mostafa_mansor_eldefrawy_vpc.id

  tags = {
    Name = "mostafa-mansor-eldefrawy-igw"
  }
}

resource "aws_route_table" "mostafa_mansor_eldefrawy_route_table" {
  vpc_id = aws_vpc.mostafa_mansor_eldefrawy_vpc.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.mostafa_mansor_eldefrawy_igw.id
  }

  tags = {
    Name = "mostafa-mansor-eldefrawy-route-table"
  }
}

resource "aws_route_table_association" "a" {
  count          = 2
  subnet_id      = aws_subnet.mostafa_mansor_eldefrawy_subnet[count.index].id
  route_table_id = aws_route_table.mostafa_mansor_eldefrawy_route_table.id
}

resource "aws_security_group" "mostafa_mansor_eldefrawy_cluster_sg" {
  vpc_id = aws_vpc.mostafa_mansor_eldefrawy_vpc.id

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "mostafa-mansor-eldefrawy-cluster-sg"
  }
}

resource "aws_security_group" "mostafa_mansor_eldefrawy_node_sg" {
  vpc_id = aws_vpc.mostafa_mansor_eldefrawy_vpc.id

  ingress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "mostafa-mansor-eldefrawy-node-sg"
  }
}

resource "aws_eks_cluster" "mostafa_mansor_eldefrawy" {
  name     = "mostafa-mansor-eldefrawy-cluster"
  role_arn = aws_iam_role.mostafa_mansor_eldefrawy_cluster_role.arn

  vpc_config {
    subnet_ids         = aws_subnet.mostafa_mansor_eldefrawy_subnet[*].id
    security_group_ids = [aws_security_group.mostafa_mansor_eldefrawy_cluster_sg.id]
  }
}

resource "aws_eks_node_group" "mostafa_mansor_eldefrawy" {
  cluster_name    = aws_eks_cluster.mostafa_mansor_eldefrawy.name
  node_group_name = "mostafa-mansor-eldefrawy-node-group"
  node_role_arn   = aws_iam_role.mostafa_mansor_eldefrawy_node_group_role.arn
  subnet_ids      = aws_subnet.mostafa_mansor_eldefrawy_subnet[*].id

  scaling_config {
    desired_size = 3
    max_size     = 3
    min_size     = 3
  }

  instance_types = ["t2.large"]

  remote_access {
    ec2_ssh_key               = var.ssh_key_name
    source_security_group_ids = [aws_security_group.mostafa_mansor_eldefrawy_node_sg.id]
  }
}

resource "aws_iam_role" "mostafa_mansor_eldefrawy_cluster_role" {
  name = "mostafa-mansor-eldefrawy-cluster-role"

  assume_role_policy = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "Service": "eks.amazonaws.com"
      },
      "Action": "sts:AssumeRole"
    }
  ]
}
EOF
}

resource "aws_iam_role_policy_attachment" "mostafa_mansor_eldefrawy_cluster_role_policy" {
  role       = aws_iam_role.mostafa_mansor_eldefrawy_cluster_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSClusterPolicy"
}

resource "aws_iam_role" "mostafa_mansor_eldefrawy_node_group_role" {
  name = "mostafa-mansor-eldefrawy-node-group-role"

  assume_role_policy = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "Service": "ec2.amazonaws.com"
      },
      "Action": "sts:AssumeRole"
    }
  ]
}
EOF
}

resource "aws_iam_role_policy_attachment" "mostafa_mansor_eldefrawy_node_group_role_policy" {
  role       = aws_iam_role.mostafa_mansor_eldefrawy_node_group_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSWorkerNodePolicy"
}

resource "aws_iam_role_policy_attachment" "mostafa_mansor_eldefrawy_node_group_cni_policy" {
  role       = aws_iam_role.mostafa_mansor_eldefrawy_node_group_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKS_CNI_Policy"
}

resource "aws_iam_role_policy_attachment" "mostafa_mansor_eldefrawy_node_group_registry_policy" {
  role       = aws_iam_role.mostafa_mansor_eldefrawy_node_group_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly"
}
