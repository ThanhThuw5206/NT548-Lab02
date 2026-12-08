variable "aws_region" {
  description = "AWS Region used by the lab workload."
  type        = string
  default     = "ap-southeast-1"
}

variable "name_prefix" {
  description = "Prefix used in the Name tags of lab resources."
  type        = string
  default     = "nt548-lab02-tf"
}

variable "availability_zone" {
  description = "Existing Availability Zone in the selected Region used by both subnets."
  type        = string

  validation {
    condition     = can(regex("^${var.aws_region}[a-z]$", var.availability_zone))
    error_message = "The Availability Zone must belong to the selected AWS Region (for example, ap-southeast-1a)."
  }
}

variable "vpc_cidr" {
  description = "IPv4 CIDR of the lab VPC."
  type        = string
  default     = "10.0.0.0/16"

  validation {
    condition     = can(cidrnetmask(var.vpc_cidr))
    error_message = "The VPC CIDR must be a valid IPv4 CIDR block."
  }
}

variable "public_subnet_cidr" {
  description = "IPv4 CIDR of the public subnet inside the VPC."
  type        = string
  default     = "10.0.1.0/24"

  validation {
    condition     = can(cidrnetmask(var.public_subnet_cidr))
    error_message = "The public subnet CIDR must be a valid IPv4 CIDR block."
  }
}

variable "private_subnet_cidr" {
  description = "IPv4 CIDR of the private subnet inside the VPC."
  type        = string
  default     = "10.0.2.0/24"

  validation {
    condition     = can(cidrnetmask(var.private_subnet_cidr))
    error_message = "The private subnet CIDR must be a valid IPv4 CIDR block."
  }
}

variable "instance_type" {
  description = "EC2 instance type compatible with the selected AMI architecture."
  type        = string
  default     = "t3.micro"
}

variable "ami_id" {
  description = "AMI override in the selected Region. If null, use the latest Amazon Linux 2023 x86_64 AMI."
  type        = string
  default     = null
}

variable "instance_profile_name" {
  description = "Existing EC2 instance profile with AmazonSSMManagedInstanceCore for Session Manager."
  type        = string

  validation {
    condition     = length(trimspace(var.instance_profile_name)) > 0
    error_message = "An EC2 instance profile name is required for Session Manager."
  }
}
