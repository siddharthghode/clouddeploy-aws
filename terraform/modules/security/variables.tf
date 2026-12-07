variable "name_prefix" {
  description = "Prefix used for naming security group resources."
  type        = string
}

variable "vpc_id" {
  description = "ID of the VPC where security groups are created."
  type        = string
}

variable "vpc_cidr" {
  description = "CIDR block of the VPC."
  type        = string
}

variable "allowed_ssh_cidr" {
  description = "Trusted CIDR block allowed to SSH into EC2 (e.g. '203.0.113.10/32'). Set to null when using AWS SSM Session Manager only."
  type        = string
  default     = null

  validation {
    condition     = var.allowed_ssh_cidr == null ? true : var.allowed_ssh_cidr != "0.0.0.0/0"
    error_message = "allowed_ssh_cidr must NOT be 0.0.0.0/0. Restrict SSH to your specific IP (/32) or set to null to use AWS SSM Session Manager."
  }
}

variable "tags" {
  description = "Common tags applied to security groups."
  type        = map(string)
  default     = {}
}
