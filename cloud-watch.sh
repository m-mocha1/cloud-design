#!/usr/bin/env bash
set -euo pipefail

# CloudWatch proof script for EKS (no Helm)
# Requirements: kubectl configured for the cluster, aws cli configured, region set or default.
# Usage:
#   bash cloudwatch-proof.sh
# Optional:
#   AWS_REGION=eu-west-1 CLUSTER_NAME=cloud-design-eks bash cloudwatch-proof.sh

AWS_REGION="${AWS_REGION:-eu-west-1}"
CLUSTER_NAME="${CLUSTER_NAME:-cloud-design-eks}"

echo "=== CloudWatch Proof (EKS) ==="
echo "Region: ${AWS_REGION}"
echo "Cluster: ${CLUSTER_NAME}"
echo

echo "== 1) Kubernetes: CloudWatch components running =="
kubectl get pods -n amazon-cloudwatch -o wide || true
echo
kubectl get daemonset -n amazon-cloudwatch -o wide || true
echo

echo "== 2) Kubernetes: expected pods exist (cloudwatch-agent + fluent-bit) =="
kubectl get pods -n amazon-cloudwatch \
  | egrep -i "cloudwatch-agent|fluent-bit|observability-controller" || true
echo

echo "== 3) AWS: Container Insights log groups exist =="
aws logs describe-log-groups \
  --region "$AWS_REGION" \
  --log-group-name-prefix "/aws/containerinsights/${CLUSTER_NAME}/" \
  --query "logGroups[*].logGroupName" \
  --output table
echo

APP_LG="/aws/containerinsights/${CLUSTER_NAME}/application"

echo "== 4) AWS: latest log streams (application log group) =="
aws logs describe-log-streams \
  --region "$AWS_REGION" \
  --log-group-name "$APP_LG" \
  --order-by LastEventTime \
  --descending \
  --max-items 10 \
  --query "logStreams[*].{name:logStreamName,last:to_string(lastEventTimestamp)}" \
  --output table
echo

echo "== 5) AWS: fetch last 20 events from the newest stream =="
STREAM_NAME="$(aws logs describe-log-streams \
  --region "$AWS_REGION" \
  --log-group-name "$APP_LG" \
  --order-by LastEventTime \
  --descending \
  --max-items 1 \
  --query "logStreams[0].logStreamName" \
  --output text)"

if [[ -z "$STREAM_NAME" || "$STREAM_NAME" == "None" ]]; then
  echo "No log streams found in $APP_LG"
  exit 1
fi

echo "Using stream:"
echo "  $STREAM_NAME"
echo

aws logs get-log-events \
  --region "$AWS_REGION" \
  --log-group-name "$APP_LG" \
  --log-stream-name "$STREAM_NAME" \
  --limit 20 \
  --query "events[*].[timestamp,message]" \
  --output table
echo

echo "== 6) AWS: ContainerInsights metrics namespace exists (quick check) =="
aws cloudwatch list-metrics \
  --region "$AWS_REGION" \
  --namespace "ContainerInsights" \
  --max-items 5 \
  --query "Metrics[*].[Namespace,MetricName]" \
  --output table
echo

echo "=== RESULT: CloudWatch Observability is running if:"
echo "- amazon-cloudwatch pods/daemonsets are Running"
echo "- /aws/containerinsights/<cluster>/ log groups exist"
echo "- get-log-events returns events"
echo "- ContainerInsights metrics exist"
