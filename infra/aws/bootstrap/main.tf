# Read the authenticated account ID; this does not create an AWS resource.
data "aws_caller_identity" "current" {}

# terraform state dosyalarının saklanacağı S3 bucket oluşturuluyor
resource "aws_s3_bucket" "terraform_state" {
  bucket        = "cloud-native-tfstate-${data.aws_caller_identity.current.account_id}-eu-north-1"
  force_destroy = false

  tags = {
    Purpose = "terraform-state"
  }

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_s3_bucket_versioning" "terraform_state" {
  # Bu ayar seyasesinde aslında yukarıda tanımlanan versioning konfigürasyonu tanımlanır
  bucket = aws_s3_bucket.terraform_state.id

  versioning_configuration {
    status = "Enabled"
  }
}

# bucket a yazılan dosylar AES256 ile şifreleniyor
resource "aws_s3_bucket_server_side_encryption_configuration" "terraform_state" {
  bucket = aws_s3_bucket.terraform_state.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# public ACL ve public policy üzerinden erişimi engelliyor
resource "aws_s3_bucket_public_access_block" "terraform_state" {
  bucket = aws_s3_bucket.terraform_state.id

  block_public_acls       = true
  ignore_public_acls      = true
  block_public_policy     = true
  restrict_public_buckets = true
}
