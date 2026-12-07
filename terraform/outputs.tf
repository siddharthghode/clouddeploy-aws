output "vpc_id" {
  description = "Custom VPC ID."
  value       = module.vpc.vpc_id
}

output "public_subnet_ids" {
  description = "Public subnet IDs."
  value       = module.vpc.public_subnet_ids
}

output "private_subnet_ids" {
  description = "Private subnet IDs."
  value       = module.vpc.private_subnet_ids
}

output "ec2_security_group_id" {
  description = "EC2 web tier security group ID."
  value       = module.security.ec2_security_group_id
}

output "private_db_security_group_id" {
  description = "Private PostgreSQL security group ID."
  value       = module.security.private_db_security_group_id
}

output "ec2_instance_id" {
  description = "Provisioned EC2 instance ID."
  value       = module.ec2.instance_id
}

output "ec2_public_ip" {
  description = "Public IPv4 address of the EC2 instance."
  value       = module.ec2.public_ip
}

output "ec2_public_dns" {
  description = "Public DNS hostname of the EC2 instance."
  value       = module.ec2.public_dns
}

output "ec2_iam_role_arn" {
  description = "ARN of the IAM role attached to the EC2 instance."
  value       = module.iam.iam_role_arn
}

output "s3_bucket_name" {
  description = "Name of the S3 bucket for uploads and backups."
  value       = module.s3.bucket_name
}

output "ssm_connect_command" {
  description = "Keyless connection command using AWS Systems Manager Session Manager."
  value       = "aws ssm start-session --target ${module.ec2.instance_id} --region ${var.aws_region}"
}
