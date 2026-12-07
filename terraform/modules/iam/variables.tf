variable "name_prefix" {
  description = "Prefix used for naming IAM resources."
  type        = string
}

variable "s3_bucket_arn" {
  description = "ARN of the S3 bucket that the EC2 instance is permitted to access."
  type        = string
}

variable "enable_ssm" {
  description = "Attach AmazonSSMManagedInstanceCore for keyless AWS Systems Manager Session Manager access."
  type        = bool
  default     = true
}

variable "tags" {
  description = "Common tags applied to IAM resources."
  type        = map(string)
  default     = {}
}
