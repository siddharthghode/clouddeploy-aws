# =============================================================================
# CloudDeploy Root Infrastructure Composition
# =============================================================================

data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  name_prefix = "${var.project_name}-${var.environment}"
  azs         = slice(data.aws_availability_zones.available.names, 0, 2)
  common_tags = {
    Project     = var.project_name
    Environment = var.environment
  }
}

module "vpc" {
  source = "./modules/vpc"

  name_prefix          = local.name_prefix
  vpc_cidr             = var.vpc_cidr
  availability_zones   = local.azs
  public_subnet_cidrs  = var.public_subnet_cidrs
  private_subnet_cidrs = var.private_subnet_cidrs
  enable_nat_gateway   = var.enable_nat_gateway
  tags                 = local.common_tags
}

module "security" {
  source = "./modules/security"

  name_prefix      = local.name_prefix
  vpc_id           = module.vpc.vpc_id
  vpc_cidr         = module.vpc.vpc_cidr_block
  allowed_ssh_cidr = var.allowed_ssh_cidr
  tags             = local.common_tags
}

module "s3" {
  source = "./modules/s3"

  bucket_prefix         = "${local.name_prefix}-artifacts"
  backup_retention_days = var.backup_retention_days
  force_destroy         = var.s3_force_destroy
  tags                  = local.common_tags
}

module "iam" {
  source = "./modules/iam"

  name_prefix   = local.name_prefix
  s3_bucket_arn = module.s3.bucket_arn
  enable_ssm    = var.enable_ssm
  tags          = local.common_tags
}

module "ec2" {
  source = "./modules/ec2"

  name_prefix               = local.name_prefix
  instance_type             = var.instance_type
  subnet_id                 = module.vpc.public_subnet_ids[0]
  security_group_ids        = [module.security.ec2_security_group_id]
  iam_instance_profile_name = module.iam.instance_profile_name
  key_name                  = var.key_name
  root_volume_size          = var.root_volume_size
  allocate_eip              = var.allocate_eip
  user_data = templatefile("${path.module}/../scripts/ec2_userdata.sh", {
    github_repo_url = var.github_repo_url
    github_branch   = var.github_branch
    s3_bucket_name  = module.s3.bucket_name
    aws_region      = var.aws_region
  })
  tags = local.common_tags
}
