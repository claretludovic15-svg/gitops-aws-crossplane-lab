provider "aws" {
  region = var.aws_region
}

variable "aws_region" {
  description = "Faritra AWS"
  type        = string
  default     = "eu-west-3"
}

module "s3_opentofu_baseline" {
  source      = "../../modules/s3-baseline"
  bucket_name = "gitops-opentofu-baseline-lab-2026"
  environment = "lab"
}
