"""Static security, structure, and configuration verification tests."""

import re
import unittest
from pathlib import Path

PROJECT_ROOT = Path(__file__).resolve().parent.parent


class RepositorySecurityAndConfigTests(unittest.TestCase):
    def test_required_structure_exists(self):
        expected_paths = [
            "app/manage.py",
            "app/requirements.txt",
            "app/clouddeploy/settings.py",
            "app/api/views.py",
            "docker/entrypoint.sh",
            "terraform/main.tf",
            "terraform/variables.tf",
            "terraform/outputs.tf",
            "terraform/modules/vpc/main.tf",
            "terraform/modules/security/main.tf",
            "terraform/modules/iam/main.tf",
            "terraform/modules/s3/main.tf",
            "terraform/modules/ec2/main.tf",
            "scripts/init_infra.sh",
            "scripts/install_docker.sh",
            "scripts/deploy.sh",
            "scripts/health_check.sh",
            "scripts/backup.sh",
            "scripts/cleanup.sh",
            "scripts/setup_ssl.sh",
            "scripts/ec2_userdata.sh",
            "nginx/nginx.conf",
            "nginx/conf.d/default.conf",
            "nginx/conf.d/https.conf.template",
            "docs/architecture.md",
            "docs/infrastructure-setup.md",
            "docs/deployment-guide.md",
            "docs/troubleshooting.md",
            "docs/cost-and-cleanup.md",
            "docs/screenshots/README.md",
            ".github/workflows/ci.yml",
            "Dockerfile",
            "docker-compose.yml",
            ".gitignore",
            ".env.example",
            "README.md",
        ]
        for rel_path in expected_paths:
            with self.subTest(path=rel_path):
                self.assertTrue((PROJECT_ROOT / rel_path).exists(), f"Missing {rel_path}")

    def test_gitignore_excludes_secrets_and_state(self):
        gitignore = (PROJECT_ROOT / ".gitignore").read_text(encoding="utf-8")
        for pattern in [".env", "*.tfstate", "*.pem", "*.key", "*.tfvars"]:
            with self.subTest(pattern=pattern):
                self.assertIn(pattern, gitignore)

    def test_no_hardcoded_aws_access_keys(self):
        akia_pattern = re.compile(r"AKIA[0-9A-Z]{16}")
        for folder in ["app", "terraform", "scripts", "docker", "nginx"]:
            for file_path in (PROJECT_ROOT / folder).rglob("*"):
                if file_path.is_file():
                    content = file_path.read_text(encoding="utf-8", errors="ignore")
                    self.assertIsNone(
                        akia_pattern.search(content),
                        f"Potential hardcoded AWS access key found in {file_path}",
                    )

    def test_postgres_not_exposed_in_compose(self):
        compose = (PROJECT_ROOT / "docker-compose.yml").read_text(encoding="utf-8")
        self.assertNotIn("5432:5432", compose)
        self.assertIn("restart: unless-stopped", compose)
        self.assertIn("healthcheck:", compose)

    def test_terraform_security_hardening(self):
        sec_vars = (PROJECT_ROOT / "terraform/modules/security/variables.tf").read_text(
            encoding="utf-8"
        )
        self.assertIn('!= "0.0.0.0/0"', sec_vars)

        ec2_main = (PROJECT_ROOT / "terraform/modules/ec2/main.tf").read_text(
            encoding="utf-8"
        )
        self.assertIn('http_tokens                 = "required"', ec2_main)
        self.assertIn("encrypted             = true", ec2_main)

        s3_main = (PROJECT_ROOT / "terraform/modules/s3/main.tf").read_text(
            encoding="utf-8"
        )
        self.assertIn("block_public_acls       = true", s3_main)
        self.assertIn("aws:SecureTransport", s3_main)


if __name__ == "__main__":
    unittest.main()
