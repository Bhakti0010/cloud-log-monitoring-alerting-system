output "app_url" {
  value = "http://${aws_instance.app.public_ip}:5000"
}

output "instance_id" {
  value = aws_instance.app.id
}

output "bucket" {
  value = aws_s3_bucket.incidents.bucket
}
