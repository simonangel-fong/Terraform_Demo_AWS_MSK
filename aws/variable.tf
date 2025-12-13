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

variable "debug" {
  type    = bool
  default = true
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

variable "vpc_subnet" {
  type = map(
    object({
      az   = string
      cidr = string
    })
  )
  default = {
    "subnet-a" = {
      az   = "ca-central-1a"
      cidr = "10.0.1.0/24"
    }
    "subnet-b" = {
      az   = "ca-central-1b"
      cidr = "10.0.2.0/24"
    }
    "subnet-d" = {
      az   = "ca-central-1d"
      cidr = "10.0.3.0/24"
    }
  }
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
