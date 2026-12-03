variable "region" {
  type    = string
  default = "ap-northeast-3"
}

variable "prefix" {
  type    = string
  default = "clm-tf"
}

variable "vpc_id" {
  description = "ID of an existing VPC (for example the default VPC)"
  type        = string
}

variable "subnet_id" {
  description = "ID of a public subnet in that VPC"
  type        = string
}

variable "my_ip_cidr" {
  description = "Your public IP with /32, e.g. 203.0.113.10/32. Only this IP can open the demo app."
  type        = string
}

variable "alert_email" {
  description = "Email address that receives the alarm notifications"
  type        = string
}

variable "error_threshold" {
  description = "Errors within one 60-second period that trigger the alarm"
  type        = number
  default     = 3
}
