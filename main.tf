provider "aws" {
  region = "us-east-1"
}

module "vpc" {
  source        = "github.com/ericdahl/tf-vpc"
  admin_ip_cidr = var.admin_cidr
}


data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

resource "aws_launch_template" "default" {
  image_id      = data.aws_ssm_parameter.al2023.value
  instance_type = "t2.medium"
  key_name      = "ec2-temp-2017-04-21"

  instance_market_options {
    market_type = "spot"

    spot_options {
      max_price = "0.046400"
    }
  }

  iam_instance_profile {
    name = aws_iam_instance_profile.ssm.name
  }

  vpc_security_group_ids = [
    module.vpc.sg_allow_egress,
    module.vpc.sg_allow_22,
    module.vpc.sg_allow_vpc,
  ]
}

resource "aws_autoscaling_group" "default" {
  launch_template {
    id      = aws_launch_template.default.id
    version = aws_launch_template.default.latest_version
  }

  max_size = 8
  min_size = 8

  vpc_zone_identifier = [
    module.vpc.subnet_public1,
    module.vpc.subnet_public2,
    module.vpc.subnet_public3,
  ]

  tag {
    key                 = "Name"
    propagate_at_launch = true
    value               = "hello-ssm"
  }
}


resource "aws_ssm_document" "ifconfig" {
  name          = "ifconfig"
  document_type = "Command"

  content = <<DOC
  {
    "schemaVersion": "1.2",
    "description": "Check ip configuration of a Linux instance.",
    "parameters": {

    },
    "runtimeConfig": {
      "aws:runShellScript": {
        "properties": [
          {
            "id": "0.aws:runShellScript",
            "runCommand": ["ifconfig"]
          }
        ]
      }
    }
  }
DOC
}

resource "aws_ssm_document" "process_count" {
  name            = "process_count"
  document_type   = "Command"
  document_format = "YAML"

  content = <<DOC
---
schemaVersion: '2.2'
description: Sample document
mainSteps:
- action: aws:runShellScript
  name: runShellScript
  inputs:
    runCommand:
    - ps auxww | wc -l
DOC
}

resource "aws_ssm_document" "uptime" {
  name            = "uptime"
  document_type   = "Command"
  document_format = "YAML"

  content = <<DOC
---
schemaVersion: '2.2'
description: Sample document
mainSteps:
- action: aws:runShellScript
  name: runShellScript
  inputs:
    runCommand:
    - uptime
DOC
}
