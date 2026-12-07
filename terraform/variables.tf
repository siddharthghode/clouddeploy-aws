variable "project_name" {
  description = "Project name used for resource naming and tagging."
  type        = string
  default     = "clouddeploy"
}

variable "environment" {
  description = "Deployment environment (dev, staging, prod)."
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "environment must be one of: dev, staging, prod."
  }
}

variable "aws_region" {
  description = "AWS region for all resources."
  type        = string
  default     = "us-east-1"
}

variable "vpc_cidr" {
  description = "CIDR block for the custom VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "public_subnet_cidrs" {
  description = "CIDR blocks for public subnets."
  type        = list(string)
  default     = ["10.0.1.0/24", "10.0.2.0/24"]
}

variable "private_subnet_cidrs" {
  description = "CIDR blocks for private subnets."
  type        = list(string)
  default     = ["10.0.11.0/24", "10.0.12.0/24"]
}

variable "enable_nat_gateway" {
  description = "Enable NAT Gateway for private subnets (disabled by default to avoid ~$32/month charge)."
  type        = bool
  default     = false
}

variable "allowed_ssh_cidr" {
  description = "Your public IP in CIDR notation (e.g., '203.0.113.10/32'). Leave null to disable SSH and use AWS SSM."
  type        = string
  default     = null
}

variable "instance_type" {
  description = "EC2 instance type."
  type        = string
  default     = "t3.micro"
}

variable "key_name" {
  description = "Existing AWS EC2 key pair name for SSH access (optional if using SSM)."
  type        = string
  default     = null
}

variable "root_volume_size" {
  description = "Root gp3 EBS volume size in GiB."
  type        = number
  default     = 20
}

variable "allocate_eip" {
  description = "Allocate a static Elastic IP for the EC2 host."
  type        = bool
  default     = false
}

variable "backup_retention_days" {
  description = "Number of days to retain backups in S3."
  type        = number
  default     = 90
}

variable "s3_force_destroy" {
  description = "Allow Terraform destroy to delete non-empty S3 bucket (use true only in ephemeral dev environments)."
  type        = bool
  default     = false
}

variable "enable_ssm" {
  description = "Enable AWS Systems Manager Session Manager policy on EC2 IAM role."
  type        = bool
  default     = true
}

variable "github_repo_url" {
  description = "GitHub repository URL cloned onto EC2 during bootstrap."
  type        = string
  default     = "https://github.com/siddharthghode/clouddeploy-aws.git"
}

variable "github_branch" {
  description = "Git branch deployed onto EC2."
  type        = string
  default     = "main"
}
