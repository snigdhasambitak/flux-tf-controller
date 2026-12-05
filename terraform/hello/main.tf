terraform {
  required_version = ">= 1.1.0"
}

variable "subject" {
  type        = string
  default     = "SWAT"
  description = "Subject to hello"
}

output "terraform_hello" {
  value = "Hello, ${var.subject}!"
}
