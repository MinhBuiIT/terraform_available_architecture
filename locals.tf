locals {
  # Common tags applied to all resources
  common_tags = {
    Environment = var.environment
    Project     = var.project_name
    ManagedBy   = "Terraform"
  }

  # Naming convention
  name_prefix = "${var.project_name}-${var.environment}"


}

resource "random_id" "bucket_suffix" {
  byte_length = 4

  // Use keepers to ensure the random ID is regenerated only when project_name or environment changes
  keepers = {
    project_name = var.project_name
    environment  = var.environment
  }
}
