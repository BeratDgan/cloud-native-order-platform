#Backend, Terraform’un state’i nerede saklayacağını belirler
terraform {
  backend "s3" {
    bucket       = "cloud-native-tfstate-114989776093-eu-north-1"
    #state dosyasının bucket içindeki path'i
    key          = "bootstrap/terraform.tfstate"
    region       = "eu-north-1"
    profile      = "cloud-native-lab"
    encrypt      = true
    use_lockfile = true
  }
}
