output "db_endpoint" {
  value = coalesce(
    try(aws_db_instance.postgres_imperative[0].endpoint, null),
    try(aws_db_instance.postgres_managed[0].endpoint, null)
  )
}

output "db_name" {
  value = coalesce(
    try(aws_db_instance.postgres_imperative[0].db_name, null),
    try(aws_db_instance.postgres_managed[0].db_name, null)
  )
}

output "db_engine_version" {
  value = coalesce(
    try(aws_db_instance.postgres_imperative[0].engine_version_actual, null),
    try(aws_db_instance.postgres_managed[0].engine_version_actual, null)
  )
}

output "master_user_secret_arn" {
  value = try(aws_db_instance.postgres_managed[0].master_user_secret[0].secret_arn, null)
}

output "bastion_public_ip" {
  value = try(aws_instance.bastion[0].public_ip, null)
}

output "bastion_ssh_command" {
  value = try("ssh -i ~/.ssh/${var.bastion_key_name}.pem ec2-user@${aws_instance.bastion[0].public_ip}", null)
}
