output "ec2_security_group_id" {
  description = "Security group ID for the EC2 application server."
  value       = aws_security_group.ec2_web.id
}

output "private_db_security_group_id" {
  description = "Security group ID for the private PostgreSQL tier."
  value       = aws_security_group.private_db.id
}
