# Cloud-Design – AWS Microservices Deployment
## Overview
This project demonstrates deploying a microservices-based application on AWS using EKS, RDS, Terraform, and CloudWatch.
The system is designed to be scalable, secure, observable, and cost-aware, following DevOps best practices.

The application consists of multiple containerized services communicating over Kubernetes networking, with managed AWS services for infrastructure concerns.

## Architecture
- Amazon EKS hosts all application containers

- Amazon RDS (PostgreSQL) stores persistent data for inventory and billing

- Elastic Load Balancer (Service type LoadBalancer) exposes the API Gateway publicly

- RabbitMQ is used for asynchronous messaging between services

- CloudWatch Container Insights collects logs and metrics from the cluste

### Architecture Diagram
```mermaid
flowchart LR
    User["User / Client"] -->|HTTP :3000| LB["AWS Elastic Load Balancer<br/>(Service: LoadBalancer)"]

    LB --> APIGW["API Gateway<br/>(K8s Deployment)"]

    APIGW --> INVAPP["Inventory App<br/>(K8s Deployment)"]
    APIGW -->|Publish messages| RMQ["RabbitMQ<br/>(StatefulSet)"]

    RMQ --> BILLAPP["Billing App<br/>(StatefulSet)"]

    INVAPP -->|PostgreSQL :5432| RDSINV["RDS Inventory DB<br/>(Private Subnet)"]
    BILLAPP -->|PostgreSQL :5432| RDSBILL["RDS Billing DB<br/>(Private Subnet)"]

    subgraph "Amazon EKS Cluster"
        APIGW
        INVAPP
        BILLAPP
        RMQ
    end

    subgraph "AWS Managed Services"
        LB
        RDSINV
        RDSBILL
        CW["CloudWatch<br/>Logs & Metrics"]
    end

    APIGW --> CW
    INVAPP --> CW
    BILLAPP --> CW

```

### Components
#### 1. API Gateway 
- Public entry point of the system
- Exposed via Kubernetes Service (LoadBalancer)
- Forwards requests to internal services
- Publishes messages to RabbitMQ for billing operations

#### 2. Inventory Service
- REST API exposed internally on port 8080
- Connected to Inventory PostgreSQL RDS
- Handles movie data

#### 3. Billing Service
- Background worker (not publicly accessible)
- Consumes messages from RabbitMQ
- Writes billing data to Billing PostgreSQL RDS

#### 3. RabbitMQ
- Message broker inside the cluster
- Decouples API Gateway from Billing Service
- Ensures asynchronous processing

#### 5. Databases (RDS)
- Two private PostgreSQL RDS instances
- Not publicly accessible
- Accessible only from inside the VPC
- SSL requirement disabled via parameter group (rds.force_ssl = 0) to match application clients

### Infrastructure as Code (Terraform)
Terraform provisions:
- VPC with public and private subnets
- Internet Gateway and routing
- EKS cluster and node group
- RDS instances and subnet group
- Security groups
- IAM roles and policies
- CloudWatch observability add-on

### Deploy infrastructure
```bash
terraform init
terraform apply
```
### Destroy everything (cost control)
```bash
terraform destroy
```
### Kubernetes Deployment
Manifests include:
- Namespace
- Secrets (credentials)
- Deployments (API Gateway, Inventory)
- StatefulSets (Billing, RabbitMQ)
- Services
- Horizontal Pod Autoscalers (HPA)

#### Apply all:
```bash
kubectl apply -f .
```

### Monitoring & Logging (CloudWatch)
#### What is enabled
- Container Insights
- Pod, node, and cluster metrics
- Application logs via Fluent Bit
- EKS control plane logs
#### Proof commands
```bash
kubectl get pods -n amazon-cloudwatch
aws logs describe-log-groups --log-group-name-prefix /aws/containerinsights
```
Log groups:
```swift
/aws/containerinsights/cloud-design-eks/application
/aws/containerinsights/cloud-design-eks/dataplane
/aws/containerinsights/cloud-design-eks/host
```

### Scalability
- Horizontal Pod Autoscaler enabled for:
   - API Gateway
   - Inventory Service
- Scales pods automatically based on CPU usage
- EKS node group can be scaled if needed

Check HPA:
```bash
kubectl get hpa -n cloud-design
```

### Security
- Databases are in private subnets
- No public DB access
- Access controlled via Security Groups
- Secrets stored in Kubernetes Secrets
- IAM roles scoped to minimum required permissions
- CloudWatch access via node IAM role

### Cost Management
- Small instance sizes (t3.small, db.t3.micro)
- No NAT Gateway (public nodes used)
- Single node group
- All resources removable via terraform destroy
- Monitoring enabled to observe resource usage

### Validation / Tests
#### Public API test
```bash
curl http://<ELB_DNS>:3000/api/movies
```
#### Internal service test

```bash 
kubectl exec -n cloud-design deploy/api-gateway-app -- \
  curl http://inventory-app:8080
```

#### Billing verification
- Check RabbitMQ UI
- Check billing logs:

```bash
kubectl logs -n cloud-design billing-app-0
```

#### Ready Explanations
- Why EKS? 
Managed Kubernetes, scalability, portability, production-grade orchestration.

- Why RDS instead of DB pods?
Persistence, backups, reliability, managed operations.

- Why RabbitMQ?
Asynchronous processing, decoupling services.

- How is monitoring done?
CloudWatch Container Insights + Fluent Bit.

- How do you control costs?
Small instances, minimal services, destroy unused resources.


