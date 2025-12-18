cd terraform/envs/dev

aws eks describe-nodegroup \
  --region eu-west-1 \
  --cluster-name cloud-design-eks \
  --nodegroup-name cloud-design-ng \
  --query "nodegroup.{Status:status,Health:health}"

ASG_NAME=$(aws eks describe-nodegroup \
  --region eu-west-1 \
  --cluster-name cloud-design-eks \
  --nodegroup-name cloud-design-ng \
  --query "nodegroup.resources.autoScalingGroups[0].name" \
  --output text)

aws autoscaling describe-scaling-activities \
  --region eu-west-1 \
  --auto-scaling-group-name "$ASG_NAME" \
  --max-items 5 \
  --query "Activities[*].{StatusCode:StatusCode,Description:Description}"

aws ec2 describe-instances \
  --region eu-west-1 \
  --filters "Name=tag:eks:cluster-name,Values=cloud-design-eks" \
            "Name=instance-state-name,Values=pending,running,stopping,stopped" \
  --query "Reservations[].Instances[].{Id:InstanceId,State:State.Name}"
