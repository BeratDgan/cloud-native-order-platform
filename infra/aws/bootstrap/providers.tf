provider "aws" {
  region  = "eu-north-1"
  profile = "cloud-native-lab"

  default_tags {
    tags = {
      Project     = "cloud-native-order-platform"
      Environment = "lab"
      ManagedBy   = "terraform"
    }
  }
}
