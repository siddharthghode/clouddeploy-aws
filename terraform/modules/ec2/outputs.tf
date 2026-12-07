output "instance_id" {
  description = "ID of the EC2 instance."
  value       = aws_instance.app.id
}

output "public_ip" {
  description = "Public IPv4 address of the EC2 instance (EIP if allocated, otherwise instance public IP)."
  value       = var.allocate_eip ? aws_eip.app[0].public_ip : aws_instance.app.public_ip
}

output "public_dns" {
  description = "Public DNS hostname of the EC2 instance."
  value       = aws_instance.app.public_dns
}

output "private_ip" {
  description = "Private IPv4 address of the EC2 instance."
  value       = aws_instance.app.private_ip
}

output "ami_id" {
  description = "Ubuntu AMI ID used for the EC2 instance."
  value       = data.aws_ami.ubuntu.id
}
