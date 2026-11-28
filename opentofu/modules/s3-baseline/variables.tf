variable "bucket_name" {
  description = "Anarana tokana ho an'ny bucket S3"
  type        = string
}

variable "environment" {
  description = "Tontolo (lab, staging, prod)"
  type        = string
  default     = "lab"
}
