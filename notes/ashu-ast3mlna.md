# EKS (Elastic Kubernetes Service)
Reason: you already have k3s manifests. EKS = managed Kubernetes on AWS → you can reuse most of your YAML.

# RDS for PostgreSQL (managed DB) Relational Database Service instance
- 1 RDS instance for inventory-db. && billing-db.

- is a managed, isolated, virtual server in the AWS cloud that runs a relational database (like MySQL, PostgreSQL, SQL Server) for you, handling tasks like backups, patching, and setup so you can focus on your application

- why did we use it 
Reason: production-style, backups + updates handled by AWS. Also, DBs are in private subnets (more secure than running Postgres in Pods).


# ECR (Elastic Container Registry)
To store your Docker images for:
inventory-app
billing-app
api-gateway-app
RabbitMQ can use official image from Docker Hub.

# ALB (Application Load Balancer) in front of api-gateway
This is what the internet hits.
ALB → api-gateway-app Service in EKS via Ingress.

# VPC with public + private subnets
Public subnets: ALB, NAT gateway.
Private subnets: EKS worker nodes, RDS databases, RabbitMQ.

# Terraform for all AWS infra
VPC, subnets, EKS, RDS, security groups, etc.

# Kubernetes manifests for all services
Deployments/StatefulSets, Services, Ingress, ConfigMaps, Secrets, HPAs later.


current_account_id = "190550533682"