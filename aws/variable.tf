# ##############################
# APP
# ##############################
variable "project" {
  type    = string
  default = "tf-demo-msk"
}

variable "env" {
  type    = string
  default = "dev"
}

# ##############################
# AWS
# ##############################
variable "aws_region" { type = string }

# ##############################
# AWS VPC
# ##############################
variable "vpc_cidr" {
  type    = string
  default = "10.0.0.0/16"
}

# ##############################
# AWS MSK
# ##############################
variable "kafka_instance_type" {
  type    = string
  default = "kafka.t3.small"
}

variable "kafka_volume_size" {
  type    = number
  default = 20
}

variable "kafka_broker_count" {
  type    = number
  default = 3
}
