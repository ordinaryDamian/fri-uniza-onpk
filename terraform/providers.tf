provider "aws" {
  region  = "eu-west-1"
  profile = "onpk"

  default_tags {
    tags = {
      Project   = "onpk-tasklist"
      ManagedBy = "Terraform"
    }
  }
}