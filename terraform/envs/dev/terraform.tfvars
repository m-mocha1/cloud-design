# terraform.tfvars
# DO NOT COMMIT THIS FILE

aws_region                 = "eu-west-1"
project_name               = "cloud-design"

eks_version                = "1.30"
eks_node_instance_type     = "t3.small"
eks_node_desired_size      = 1
eks_node_min_size          = 1
eks_node_max_size          = 2

db_username                = "mjnon"
db_password                = "12345678"
