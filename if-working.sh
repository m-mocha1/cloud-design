#!/usr/bin/env bash
cd terraform/envs/dev


REGION="eu-west-1"

echo "=== Checking AWS resources in region: $REGION ==="

echo
echo "EC2 instances..."
EC2_IDS=$(aws ec2 describe-instances \
  --region "$REGION" \
  --query "Reservations[].Instances[].InstanceId" \
  --output table)

if [ -z "$EC2_IDS" ]; then
  echo "  OK: No EC2 instances running."
else
  echo "  WARNING: EC2 instances running: $EC2_IDS"
fi

echo
echo "EKS clusters..."
EKS_CLUSTERS=$(aws eks list-clusters \
  --region "$REGION" \
  --query "clusters[]" \
  --output text)

if [ -z "$EKS_CLUSTERS" ]; then
  echo "  OK: No EKS clusters."
else
  echo "  WARNING: EKS clusters exist: $EKS_CLUSTERS"
fi

echo
echo "RDS instances..."
RDS_INSTANCES=$(aws rds describe-db-instances \
  --region "$REGION" \
  --query "DBInstances[].DBInstanceIdentifier" \
  --output text)

if [ -z "$RDS_INSTANCES" ]; then
  echo "  OK: No RDS DB instances."
else
  echo "  WARNING: RDS DB instances exist: $RDS_INSTANCES"
fi

echo
echo "Load Balancers (ALB/NLB)..."
LBS=$(aws elbv2 describe-load-balancers \
  --region "$REGION" \
  --query "LoadBalancers[].LoadBalancerName" \
  --output text)

if [ -z "$LBS" ]; then
  echo "  OK: No load balancers."
else
  echo "  WARNING: Load balancers exist: $LBS"
fi

echo
echo "NAT Gateways..."
NATS=$(aws ec2 describe-nat-gateways \
  --region "$REGION" \
  --query "NatGateways[].NatGatewayId" \
  --output text)

if [ -z "$NATS" ]; then
  echo "  OK: No NAT gateways."
else
  echo "  WARNING: NAT gateways exist: $NATS"
fi

echo
echo "=== Check complete ==="
