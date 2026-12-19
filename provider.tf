provider "aws" {
  region = var.region
  alias  = "primary"
  default_tags {
    tags = local.common_tags
  }
}
