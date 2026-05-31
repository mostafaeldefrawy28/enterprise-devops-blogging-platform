# Archived Optional AWS EKS Terraform

This directory is archived historical infrastructure for an AWS EKS-based deployment. It is not part of the default deployment path for Enterprise DevOps Blogging Platform.

The active Kubernetes deployment is cloud-neutral and lives in:

```text
kubernetes/
```

Use this archive only if you deliberately want to experiment with AWS EKS. The application, Helm chart, Argo CD manifests, and Jenkins pipeline no longer depend on this directory.

## Historical Workflow

```bash
terraform init
terraform fmt
terraform validate
terraform plan
terraform apply
aws eks update-kubeconfig --region ap-southeast-1 --name mostafa-mansor-eldefrawy-cluster
```

## Credentials

The Terraform AWS provider still requires AWS credentials if you run this archive:

```bash
aws configure --profile mostafa
aws sts get-caller-identity --profile mostafa
cp terraform.tfvars.example terraform.tfvars
```

Example `terraform.tfvars`:

```hcl
aws_region   = "ap-southeast-1"
aws_profile  = "mostafa"
ssh_key_name = "YOUR_EC2_KEY_PAIR_NAME"
```

Do not commit real credentials or local `terraform.tfvars` files.
