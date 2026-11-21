terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
  }
}

variable "repository_names" {
  description = "Names of the private ECR repositories."
  type        = set(string)
}

resource "aws_ecr_repository" "service" {
  for_each = var.repository_names

  name                 = each.key
  image_tag_mutability = "IMMUTABLE"
  force_delete         = false

  encryption_configuration {
    encryption_type = "AES256"
  }
}

output "repository_urls" {
  description = "ECR repository URLs keyed by service name."
  value       = { for name, repo in aws_ecr_repository.service : name => repo.repository_url }
}
