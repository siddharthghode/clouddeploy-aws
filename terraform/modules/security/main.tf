# =============================================================================
# Security Module - Least-Privilege Security Groups
# =============================================================================

resource "aws_security_group" "ec2_web" {
  name        = "${var.name_prefix}-ec2-web-sg"
  description = "Least-privilege security group for CloudDeploy EC2 application host"
  vpc_id      = var.vpc_id

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-ec2-web-sg"
  })
}

# HTTP (port 80) - Required for HTTP->HTTPS redirect & Let's Encrypt ACME HTTP-01
resource "aws_vpc_security_group_ingress_rule" "http" {
  security_group_id = aws_security_group.ec2_web.id
  description       = "Allow HTTP from internet for TLS redirect and ACME challenge"
  cidr_ipv4         = "0.0.0.0/0"
  from_port         = 80
  to_port           = 80
  ip_protocol       = "tcp"
}

# HTTPS (port 443) - Encrypted application traffic
resource "aws_vpc_security_group_ingress_rule" "https" {
  security_group_id = aws_security_group.ec2_web.id
  description       = "Allow HTTPS from internet"
  cidr_ipv4         = "0.0.0.0/0"
  from_port         = 443
  to_port           = 443
  ip_protocol       = "tcp"
}

# SSH (port 22) - Restricted strictly to operator CIDR (never 0.0.0.0/0)
resource "aws_vpc_security_group_ingress_rule" "ssh" {
  count             = var.allowed_ssh_cidr != null ? 1 : 0
  security_group_id = aws_security_group.ec2_web.id
  description       = "Allow SSH only from trusted admin CIDR"
  cidr_ipv4         = var.allowed_ssh_cidr
  from_port         = 22
  to_port           = 22
  ip_protocol       = "tcp"
}

# Outbound HTTPS (443) for AWS APIs (S3/SSM), GitHub, Docker Hub, apt TLS, Certbot
resource "aws_vpc_security_group_egress_rule" "egress_https" {
  security_group_id = aws_security_group.ec2_web.id
  description       = "Allow outbound HTTPS for package updates, GitHub, Docker, and AWS APIs"
  cidr_ipv4         = "0.0.0.0/0"
  from_port         = 443
  to_port           = 443
  ip_protocol       = "tcp"
}

# Outbound HTTP (80) for Ubuntu apt repositories and OCSP/CRL checks
resource "aws_vpc_security_group_egress_rule" "egress_http" {
  security_group_id = aws_security_group.ec2_web.id
  description       = "Allow outbound HTTP for OS package mirrors"
  cidr_ipv4         = "0.0.0.0/0"
  from_port         = 80
  to_port           = 80
  ip_protocol       = "tcp"
}

# Outbound DNS (UDP/TCP 53) within VPC resolver
resource "aws_vpc_security_group_egress_rule" "egress_dns_udp" {
  security_group_id = aws_security_group.ec2_web.id
  description       = "Allow outbound DNS UDP to VPC CIDR"
  cidr_ipv4         = var.vpc_cidr
  from_port         = 53
  to_port           = 53
  ip_protocol       = "udp"
}

resource "aws_vpc_security_group_egress_rule" "egress_dns_tcp" {
  security_group_id = aws_security_group.ec2_web.id
  description       = "Allow outbound DNS TCP to VPC CIDR"
  cidr_ipv4         = var.vpc_cidr
  from_port         = 53
  to_port           = 53
  ip_protocol       = "tcp"
}

# Outbound NTP (UDP 123) for clock synchronization (required for AWS SigV4)
resource "aws_vpc_security_group_egress_rule" "egress_ntp" {
  security_group_id = aws_security_group.ec2_web.id
  description       = "Allow outbound NTP for AWS SigV4 clock sync"
  cidr_ipv4         = "0.0.0.0/0"
  from_port         = 123
  to_port           = 123
  ip_protocol       = "udp"
}

# --- Private Database Tier Security Group (Never exposed publicly) ---
resource "aws_security_group" "private_db" {
  name        = "${var.name_prefix}-private-db-sg"
  description = "Private PostgreSQL security group accepting traffic only from EC2 web tier"
  vpc_id      = var.vpc_id

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-private-db-sg"
  })
}

resource "aws_vpc_security_group_ingress_rule" "db_from_ec2" {
  security_group_id            = aws_security_group.private_db.id
  description                  = "Allow PostgreSQL (5432) only from EC2 web security group"
  referenced_security_group_id = aws_security_group.ec2_web.id
  from_port                    = 5432
  to_port                      = 5432
  ip_protocol                  = "tcp"
}

resource "aws_vpc_security_group_egress_rule" "ec2_to_db" {
  security_group_id            = aws_security_group.ec2_web.id
  description                  = "Allow EC2 to reach private PostgreSQL tier"
  referenced_security_group_id = aws_security_group.private_db.id
  from_port                    = 5432
  to_port                      = 5432
  ip_protocol                  = "tcp"
}
