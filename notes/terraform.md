# use this after each step 
- You can stop all these costs at any time with:
```bash 
cd terraform/envs/dev
terraform destroy
```

# what is terraform
Terraform is a tool, not a service on AWS.
It’s a program you run on your machine to create and manage cloud resources (AWS, Azure, etc.) using code.

- Terraform is:

An Infrastructure as Code (IaC) tool.
You write configuration files (.tf) that describe what you want:
VPCs, subnets
EC2 instances
RDS databases
Security groups
ECS/EKS clusters
Terraform then talks to AWS using your access key / secret key and creates those resources for you.
You don’t click in the AWS console; you describe everything in code.

# 2. What is inside .tf files?

.tf files (HCL: HashiCorp Configuration Language) usually contain:
provider block (which cloud, which region)
resource blocks (what to create)
variables, outputs, sometimes modules
exam
```hcl

provider "aws" {
  region = "il-central-1"
}

resource "aws_instance" "web" {
  ami           = "ami-12345678"
  instance_type = "t2.micro"

  In AWS us-central-1, 
  create one EC2 instance using this AMI and type t2.micro.
}
```
# 3. What happens when you run terraform apply?

When you run terraform apply, Terraform looks at your .tf files, compares them to what exists in AWS, and then creates/changes/deletes AWS resources so that reality matches your code.

1. terraform init
Downloads the AWS provider plugin
Prepares the working directory

2. terraform plan
eads your .tf files

Reads the state file (terraform.tfstate) which represents what is currently created

Talks to AWS to see what actually exists
Calculates the difference:
What needs to be created
What needs to be changed
What needs to be destroyed
Shows you a plan:
+ create, ~ change, - destroy

3. terraform apply
Does the same as plan but then executes the changes:
Calls AWS APIs:
CreateVpc
RunInstances
CreateDBInstance
etc.
Waits until each resource is created/updated/destroyed
Updates the state file so Terraform knows what exists

# 4.What happens if you change the .tf file and apply again?

- terraform plan will show:
    - ~ modify aws_instance.web from t2.micro to t3.micro
- terraform apply will:
- Stop/replace/modify the instance as needed
- Update state

Terraform is declarative
You don’t tell it “how” to change step by step; you tell it what you want, and it figures out the actions.

# What if you delete a resource from .tf?
Terraform will see:
Resource exists in state
Resource no longer in config
Result:
Terraform will destroy that resource in AWS.

# Summary Table
| Resource       | Free Tier      | Cost       | Safe?             |
| -------------- | -------------- | ---------- | ----------------- |
| VPC + Subnets  | 🟢 Free        | $0.00      | Safe              |
| EKS Cluster    | ❌ No free tier | $0.10/hr   | Destroy after use |
| EC2 Nodes      | ❌ No free tier | ~$0.02/hr  | Destroy after use |
| RDS PostgreSQL | ❌ No free tier | ~$0.025/hr | Can avoid using   |
| ALB            | ❌ No free tier | $0.02/hr   | Optional          |
| ECR            | 🟡 Mostly free | low        | Safe              |
| S3             | 🟢 free tier   | low        | Safe              |
| CloudWatch     | 🟡 Mostly free | low        | Safe              |

# what eks.tf 
aws_eks_cluster.main
Creates the Kubernetes control plane in il-central-1.
Uses all subnets so the control plane can talk to nodes in private subnets.
This is the part that costs about $0.10/hour once created.
aws_eks_node_group.default
Creates 1 worker node (desired_size = 1) of type t3.small in private subnets.
This costs roughly a few cents per hour.
Can temporarily scale to 2 nodes (max_size = 2) if needed.

