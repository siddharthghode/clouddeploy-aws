variable "bucket_prefix" {
  description = "Prefix for the globally unique S3 bucket name."
  type        = string
}

variable "backup_retention_days" {
  description = "Number of days to retain database backups under backups/ prefix."
  type        = number
  default     = 90
}

variable "force_destroy" {
  description = "Allow destroying non-empty S3 bucket during cleanup. Keep false in production."
  type        = bool
  default     = false
}

variable "tags" {
  description = "Common tags applied to the S3 bucket."
  type        = map(string)
  default     = {}
}
