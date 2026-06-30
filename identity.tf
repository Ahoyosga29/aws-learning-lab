data "aws_caller_identity" "current" {}

output "authenticated_identity" {
  description = "Identidad AWS utilizada por Terraform."
  value       = data.aws_caller_identity.current.arn
}