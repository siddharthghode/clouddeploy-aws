variable "name_prefix" {
  description = "Prefix used for naming the EC2 instance."
  type        = string
}

variable "instance_type" {
  description = "EC2 instance type (t3.micro is Free Tier eligible and cost-conscious)."
  type        = string
  default     = "t3.micro"
}

variable "subnet_id" {
  description = "Public subnet ID where the EC2 instance is launched."
  type        = string
}

variable "security_group_ids" {
  description = "List of security group IDs attached to the EC2 instance."
  type        = list(string)
}

variable "iam_instance_profile_name" {
  description = "Name of the IAM instance profile attached to EC2."
  type        = string
}

variable "key_name" {
  description = "Optional EC2 SSH key pair name. Leave null when using AWS SSM Session Manager."
  type        = string
  default     = null
}

variable "root_volume_size" {
  description = "Size of the encrypted gp3 root EBS volume in GiB."
  type        = number
  default     = 20
}

variable "allocate_eip" {
  description = "Attach a static Elastic IP to the EC2 instance."
  type        = bool
  default     = false
}

variable "user_data" {
  description = "Cloud-init bootstrap script content."
  type        = string
  default     = ""
}

variable "tags" {
  description = "Common tags applied to EC2 resources."
  type        = map(string)
  default     = {}
}
