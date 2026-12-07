# =============================================================================
# IAM Module - Least-Privilege EC2 Role & Instance Profile (No Access Keys)
# =============================================================================

data "aws_iam_policy_document" "ec2_assume_role" {
  statement {
    sid     = "EC2AssumeRole"
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "ec2" {
  name               = "${var.name_prefix}-ec2-role"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume_role.json

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-ec2-role"
  })
}

data "aws_iam_policy_document" "s3_least_privilege" {
  statement {
    sid    = "AllowListProjectBucket"
    effect = "Allow"
    actions = [
      "s3:ListBucket",
      "s3:GetBucketLocation"
    ]
    resources = [var.s3_bucket_arn]
  }

  statement {
    sid    = "AllowReadWriteUploadsAndBackups"
    effect = "Allow"
    actions = [
      "s3:GetObject",
      "s3:PutObject",
      "s3:DeleteObject"
    ]
    resources = [
      "${var.s3_bucket_arn}/uploads/*",
      "${var.s3_bucket_arn}/backups/*"
    ]
  }
}

resource "aws_iam_policy" "s3_access" {
  name        = "${var.name_prefix}-ec2-s3-policy"
  description = "Least-privilege S3 access scoped to CloudDeploy uploads and backups prefixes"
  policy      = data.aws_iam_policy_document.s3_least_privilege.json

  tags = var.tags
}

resource "aws_iam_role_policy_attachment" "s3_access" {
  role       = aws_iam_role.ec2.name
  policy_arn = aws_iam_policy.s3_access.arn
}

# Optional AWS SSM Session Manager access (enables SSH-free remote administration)
resource "aws_iam_role_policy_attachment" "ssm_core" {
  count      = var.enable_ssm ? 1 : 0
  role       = aws_iam_role.ec2.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "ec2" {
  name = "${var.name_prefix}-ec2-instance-profile"
  role = aws_iam_role.ec2.name

  tags = var.tags
}
