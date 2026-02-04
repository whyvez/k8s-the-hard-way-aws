#!/bin/bash
# Generate Ansible inventory from Terraform outputs

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
TERRAFORM_DIR="$PROJECT_DIR/terraform"
ANSIBLE_DIR="$PROJECT_DIR/ansible"

# Check if OpenTofu is initialized
if [ ! -d "$TERRAFORM_DIR/.terraform" ]; then
    echo "Error: OpenTofu not initialized. Run 'tofu init' first."
    exit 1
fi

# Get OpenTofu outputs
cd "$TERRAFORM_DIR"

echo "Fetching OpenTofu outputs..."

BASTION_IP=$(tofu output -raw bastion_public_ip 2>/dev/null)
CLUSTER_NAME=$(tofu output -raw cluster_name 2>/dev/null)
API_LB_DNS=$(tofu output -raw kubernetes_api_lb_dns 2>/dev/null)
POD_CIDR=$(tofu output -raw pod_cidr 2>/dev/null)
SERVICE_CIDR=$(tofu output -raw service_cidr 2>/dev/null)
KUBERNETES_VERSION=$(tofu output -raw kubernetes_version 2>/dev/null)

# Get controller IPs and hostnames
CONTROLLER_IPS=($(tofu output -json controller_private_ips | jq -r '.[]'))
CONTROLLER_HOSTNAMES=($(tofu output -json controller_hostnames | jq -r '.[]'))

# Get worker IPs, hostnames, and pod CIDRs
WORKER_IPS=($(tofu output -json worker_private_ips | jq -r '.[]'))
WORKER_HOSTNAMES=($(tofu output -json worker_hostnames | jq -r '.[]'))
WORKER_POD_CIDRS=($(tofu output -json worker_pod_cidrs | jq -r '.[]'))

# Build controller hosts section
CONTROLLER_HOSTS=""
for i in "${!CONTROLLER_HOSTNAMES[@]}"; do
    CONTROLLER_HOSTS+="        ${CONTROLLER_HOSTNAMES[$i]}:
          ansible_host: ${CONTROLLER_IPS[$i]}
"
done

# Build worker hosts section
WORKER_HOSTS=""
for i in "${!WORKER_HOSTNAMES[@]}"; do
    WORKER_HOSTS+="        ${WORKER_HOSTNAMES[$i]}:
          ansible_host: ${WORKER_IPS[$i]}
          pod_cidr: ${WORKER_POD_CIDRS[$i]}
"
done

# Generate inventory file
cat > "$ANSIBLE_DIR/inventory/hosts.yml" << EOF
# Ansible Inventory - Generated from Terraform outputs
# Generated at: $(date -u +"%Y-%m-%dT%H:%M:%SZ")

all:
  vars:
    ansible_user: ubuntu
    ansible_ssh_private_key_file: "{{ playbook_dir }}/../../${CLUSTER_NAME}-key.pem"
    ansible_ssh_common_args: '-o ProxyCommand="ssh -o StrictHostKeyChecking=no -i {{ playbook_dir }}/../../${CLUSTER_NAME}-key.pem -W %h:%p ubuntu@${BASTION_IP}"'

    # Cluster configuration
    cluster_name: "${CLUSTER_NAME}"
    kubernetes_version: "${KUBERNETES_VERSION}"
    api_lb_dns: "${API_LB_DNS}"
    pod_cidr: "${POD_CIDR}"
    service_cidr: "${SERVICE_CIDR}"
    cluster_dns: "10.32.0.10"

  children:
    bastion:
      hosts:
        bastion:
          ansible_host: ${BASTION_IP}
          ansible_ssh_common_args: ''
      vars:
        ansible_ssh_common_args: ''

    controllers:
      hosts:
${CONTROLLER_HOSTS}
      vars:
        node_role: controller

    workers:
      hosts:
${WORKER_HOSTS}
      vars:
        node_role: worker

    k8s_cluster:
      children:
        controllers:
        workers:
EOF

echo "Ansible inventory generated at: $ANSIBLE_DIR/inventory/hosts.yml"
echo ""
echo "Cluster Information:"
echo "  Cluster Name: $CLUSTER_NAME"
echo "  Bastion IP: $BASTION_IP"
echo "  API Load Balancer: $API_LB_DNS"
echo "  Kubernetes Version: $KUBERNETES_VERSION"
echo ""
echo "Controllers:"
for i in "${!CONTROLLER_HOSTNAMES[@]}"; do
    echo "  - ${CONTROLLER_HOSTNAMES[$i]}: ${CONTROLLER_IPS[$i]}"
done
echo ""
echo "Workers:"
for i in "${!WORKER_HOSTNAMES[@]}"; do
    echo "  - ${WORKER_HOSTNAMES[$i]}: ${WORKER_IPS[$i]} (Pod CIDR: ${WORKER_POD_CIDRS[$i]})"
done
echo ""
echo "SSH to bastion: ssh -i ${PROJECT_DIR}/${CLUSTER_NAME}-key.pem ubuntu@${BASTION_IP}"
echo "SSH to master-0: ssh -J ubuntu@${BASTION_IP} -i ${PROJECT_DIR}/${CLUSTER_NAME}-key.pem ubuntu@${CONTROLLER_IPS[0]}"
