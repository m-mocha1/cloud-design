#!/usr/bin/env bash
set -euo pipefail

# destroy-vpc.sh
# Usage:
#   ./destroy-vpc.sh vpc-xxxxxxxxxxxxxxx eu-west-1
#
# Destroys as much as possible inside the VPC, then deletes the VPC.
# Requires: awscli configured + permissions.

VPC_ID="${1:-}"
REGION="${2:-eu-west-1}"

if [[ -z "${VPC_ID}" ]]; then
  echo "Usage: $0 <vpc-id> [region]"
  exit 1
fi

echo "[*] Target VPC: ${VPC_ID} (${REGION})"
echo "[!] This will DELETE resources in the VPC. Ctrl+C to abort."
sleep 2

awsr() { aws --region "$REGION" "$@"; }

delete_elbv2_in_vpc() {
  local arns
  arns="$(awsr elbv2 describe-load-balancers \
    --query "LoadBalancers[?VpcId=='${VPC_ID}'].LoadBalancerArn" --output text 2>/dev/null || true)"
  if [[ -n "${arns}" ]]; then
    echo "[*] Deleting ELBv2 load balancers..."
    for arn in ${arns}; do
      echo "  - ${arn}"
      awsr elbv2 delete-load-balancer --load-balancer-arn "${arn}" || true
    done
  fi
}

delete_elb_classic_in_vpc() {
  local names
  names="$(awsr elb describe-load-balancers \
    --query "LoadBalancerDescriptions[?VPCId=='${VPC_ID}'].LoadBalancerName" --output text 2>/dev/null || true)"
  if [[ -n "${names}" ]]; then
    echo "[*] Deleting classic ELBs..."
    for n in ${names}; do
      echo "  - ${n}"
      awsr elb delete-load-balancer --load-balancer-name "${n}" || true
    done
  fi
}

delete_vpc_endpoints() {
  local ids
  ids="$(awsr ec2 describe-vpc-endpoints \
    --filters Name=vpc-id,Values="${VPC_ID}" \
    --query "VpcEndpoints[].VpcEndpointId" --output text 2>/dev/null || true)"
  if [[ -n "${ids}" ]]; then
    echo "[*] Deleting VPC endpoints..."
    awsr ec2 delete-vpc-endpoints --vpc-endpoint-ids ${ids} || true
  fi
}

delete_nat_gateways() {
  local nats
  nats="$(awsr ec2 describe-nat-gateways \
    --filter Name=vpc-id,Values="${VPC_ID}" Name=state,Values=available,pending \
    --query "NatGateways[].NatGatewayId" --output text 2>/dev/null || true)"
  if [[ -n "${nats}" ]]; then
    echo "[*] Deleting NAT gateways (this may take a few minutes)..."
    for nat in ${nats}; do
      echo "  - ${nat}"
      awsr ec2 delete-nat-gateway --nat-gateway-id "${nat}" || true
    done
  fi
}

release_eips_unassociated() {
  # Only safe to release EIPs that are NOT associated anymore
  local allocs
  allocs="$(awsr ec2 describe-addresses \
    --query "Addresses[?AssociationId==null].AllocationId" --output text 2>/dev/null || true)"
  if [[ -n "${allocs}" ]]; then
    echo "[*] Releasing unassociated Elastic IPs..."
    for a in ${allocs}; do
      echo "  - ${a}"
      awsr ec2 release-address --allocation-id "${a}" || true
    done
  fi
}

terminate_instances_in_vpc() {
  local ids
  ids="$(awsr ec2 describe-instances \
    --filters Name=vpc-id,Values="${VPC_ID}" Name=instance-state-name,Values=pending,running,stopping,stopped \
    --query "Reservations[].Instances[].InstanceId" --output text 2>/dev/null || true)"
  if [[ -n "${ids}" ]]; then
    echo "[*] Terminating EC2 instances in VPC..."
    awsr ec2 terminate-instances --instance-ids ${ids} >/dev/null || true
  fi
}

delete_enis_in_vpc() {
  # Try deleting ENIs that have no attachment (attached ENIs must be released by deleting their owner).
  local enis
  enis="$(awsr ec2 describe-network-interfaces \
    --filters Name=vpc-id,Values="${VPC_ID}" \
    --query "NetworkInterfaces[?Attachment==null].NetworkInterfaceId" --output text 2>/dev/null || true)"
  if [[ -n "${enis}" ]]; then
    echo "[*] Deleting unattached network interfaces (ENIs)..."
    for eni in ${enis}; do
      echo "  - ${eni}"
      awsr ec2 delete-network-interface --network-interface-id "${eni}" || true
    done
  fi
}

detach_delete_igw() {
  local igw
  igw="$(awsr ec2 describe-internet-gateways \
    --filters Name=attachment.vpc-id,Values="${VPC_ID}" \
    --query "InternetGateways[].InternetGatewayId" --output text 2>/dev/null || true)"
  if [[ -n "${igw}" ]]; then
    echo "[*] Detaching + deleting Internet Gateway..."
    for g in ${igw}; do
      echo "  - ${g}"
      awsr ec2 detach-internet-gateway --internet-gateway-id "${g}" --vpc-id "${VPC_ID}" || true
      awsr ec2 delete-internet-gateway --internet-gateway-id "${g}" || true
    done
  fi
}

delete_non_default_sgs() {
  local sgs
  sgs="$(awsr ec2 describe-security-groups \
    --filters Name=vpc-id,Values="${VPC_ID}" \
    --query "SecurityGroups[?GroupName!='default'].GroupId" --output text 2>/dev/null || true)"
  if [[ -n "${sgs}" ]]; then
    echo "[*] Deleting non-default security groups..."
    for sg in ${sgs}; do
      echo "  - ${sg}"
      awsr ec2 delete-security-group --group-id "${sg}" || true
    done
  fi
}

delete_non_main_route_tables() {
  # Delete all route tables except the main one
  local rts main
  main="$(awsr ec2 describe-route-tables \
    --filters Name=vpc-id,Values="${VPC_ID}" \
    --query "RouteTables[?Associations[0].Main==\`true\`].RouteTableId" --output text 2>/dev/null || true)"
  rts="$(awsr ec2 describe-route-tables \
    --filters Name=vpc-id,Values="${VPC_ID}" \
    --query "RouteTables[].RouteTableId" --output text 2>/dev/null || true)"
  if [[ -n "${rts}" ]]; then
    echo "[*] Deleting non-main route tables..."
    for rt in ${rts}; do
      if [[ "${rt}" != "${main}" ]]; then
        echo "  - ${rt}"
        awsr ec2 delete-route-table --route-table-id "${rt}" || true
      fi
    done
  fi
}

delete_non_default_nacls() {
  local acls
  acls="$(awsr ec2 describe-network-acls \
    --filters Name=vpc-id,Values="${VPC_ID}" \
    --query "NetworkAcls[?IsDefault==\`false\`].NetworkAclId" --output text 2>/dev/null || true)"
  if [[ -n "${acls}" ]]; then
    echo "[*] Deleting non-default network ACLs..."
    for acl in ${acls}; do
      echo "  - ${acl}"
      awsr ec2 delete-network-acl --network-acl-id "${acl}" || true
    done
  fi
}

delete_subnets() {
  local subs
  subs="$(awsr ec2 describe-subnets \
    --filters Name=vpc-id,Values="${VPC_ID}" \
    --query "Subnets[].SubnetId" --output text 2>/dev/null || true)"
  if [[ -n "${subs}" ]]; then
    echo "[*] Deleting subnets..."
    for s in ${subs}; do
      echo "  - ${s}"
      awsr ec2 delete-subnet --subnet-id "${s}" || true
    done
  fi
}

reset_delete_dhcp_options() {
  # If a custom DHCP options set exists, re-associate to 'default' then delete the custom one.
  local dopt
  dopt="$(awsr ec2 describe-vpcs --vpc-ids "${VPC_ID}" --query "Vpcs[0].DhcpOptionsId" --output text 2>/dev/null || true)"
  if [[ -n "${dopt}" && "${dopt}" != "default" && "${dopt}" == dopt-* ]]; then
    echo "[*] VPC has custom DHCP options: ${dopt}"
    echo "    Re-associating VPC to AWS default DHCP options..."
    awsr ec2 associate-dhcp-options --dhcp-options-id default --vpc-id "${VPC_ID}" || true
    echo "    Deleting custom DHCP options set..."
    awsr ec2 delete-dhcp-options --dhcp-options-id "${dopt}" || true
  fi
}

delete_flow_logs() {
  local fl
  fl="$(awsr ec2 describe-flow-logs \
    --filter Name=resource-id,Values="${VPC_ID}" \
    --query "FlowLogs[].FlowLogId" --output text 2>/dev/null || true)"
  if [[ -n "${fl}" ]]; then
    echo "[*] Deleting VPC flow logs..."
    awsr ec2 delete-flow-logs --flow-log-ids ${fl} || true
  fi
}

delete_vpc_peering() {
  local pcx
  pcx="$(awsr ec2 describe-vpc-peering-connections \
    --query "VpcPeeringConnections[?RequesterVpcInfo.VpcId=='${VPC_ID}' || AccepterVpcInfo.VpcId=='${VPC_ID}'].VpcPeeringConnectionId" \
    --output text 2>/dev/null || true)"
  if [[ -n "${pcx}" ]]; then
    echo "[*] Deleting VPC peering connections..."
    for p in ${pcx}; do
      echo "  - ${p}"
      awsr ec2 delete-vpc-peering-connection --vpc-peering-connection-id "${p}" || true
    done
  fi
}

echo "[*] Phase 1: delete higher-level services that create hidden dependencies"
delete_elbv2_in_vpc
delete_elb_classic_in_vpc
delete_vpc_endpoints
delete_flow_logs
delete_vpc_peering
terminate_instances_in_vpc
delete_nat_gateways

echo "[*] Phase 2: cleanup network leftovers"
# NAT deletion is async; give AWS some time to release resources
sleep 5
delete_enis_in_vpc
release_eips_unassociated
detach_delete_igw

echo "[*] Phase 3: delete VPC-level dependencies"
delete_non_default_sgs
delete_non_default_nacls
delete_non_main_route_tables
delete_subnets
reset_delete_dhcp_options

echo "[*] Final: delete VPC"
awsr ec2 delete-vpc --vpc-id "${VPC_ID}"

echo "[✓] Done. VPC delete requested: ${VPC_ID}"
