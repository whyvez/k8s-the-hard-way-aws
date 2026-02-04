# Kubernetes the Hard Way on AWS

Deploy a production-grade Kubernetes cluster from scratch on AWS using OpenTofu and Ansible.

## Architecture

```
┌─────────────────────────────────────────────────────────────────────┐
│                         VPC (10.0.0.0/16)                           │
│  ┌─────────────────────────────────────────────────────────────┐   │
│  │                    Public Subnets                            │   │
│  │  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐          │   │
│  │  │ us-east-1a  │  │ us-east-1b  │  │ us-east-1c  │          │   │
│  │  │ 10.0.1.0/24 │  │ 10.0.2.0/24 │  │ 10.0.3.0/24 │          │   │
│  │  └─────────────┘  └─────────────┘  └─────────────┘          │   │
│  └─────────────────────────────────────────────────────────────┘   │
│                              │                                      │
│                    ┌─────────┴─────────┐                           │
│                    │   NLB (API:6443)  │                           │
│                    └─────────┬─────────┘                           │
│                              │                                      │
│  ┌───────────────────────────┼───────────────────────────────┐     │
│  │              Control Plane Nodes (Private)                 │     │
│  │  ┌──────────┐      ┌──────────┐      ┌──────────┐         │     │
│  │  │ master-0 │      │ master-1 │      │ master-2 │         │     │
│  │  │ t3.medium│      │ t3.medium│      │ t3.medium│         │     │
│  │  │ etcd     │      │ etcd     │      │ etcd     │         │     │
│  │  │ api-srv  │      │ api-srv  │      │ api-srv  │         │     │
│  │  │ ctrl-mgr │      │ ctrl-mgr │      │ ctrl-mgr │         │     │
│  │  │ scheduler│      │ scheduler│      │ scheduler│         │     │
│  │  └──────────┘      └──────────┘      └──────────┘         │     │
│  └───────────────────────────────────────────────────────────┘     │
│                                                                     │
│  ┌───────────────────────────────────────────────────────────┐     │
│  │                Worker Nodes (Private)                      │     │
│  │       ┌──────────┐              ┌──────────┐              │     │
│  │       │ worker-0 │              │ worker-1 │              │     │
│  │       │ t3.medium│              │ t3.medium│              │     │
│  │       │containerd│              │containerd│              │     │
│  │       │ kubelet  │              │ kubelet  │              │     │
│  │       │kube-proxy│              │kube-proxy│              │     │
│  │       └──────────┘              └──────────┘              │     │
│  └───────────────────────────────────────────────────────────┘     │
│                                                                     │
│  Pod CIDR: 10.200.0.0/16  │  Service CIDR: 10.32.0.0/24           │
│  CNI: Cilium                                                        │
└─────────────────────────────────────────────────────────────────────┘
```

## Components

| Component | Version |
|-----------|---------|
| Kubernetes | 1.30.0 |
| etcd | 3.5.12 |
| containerd | 1.7.14 |
| Cilium | 0.15.23 |
| OS | Ubuntu 24.04 LTS |

## Prerequisites

- AWS CLI configured with appropriate credentials
- OpenTofu >= 1.6.0
- Ansible >= 2.15
- Python packages: `community.crypto` collection for Ansible
- jq (for the inventory script)

## Quick Start

### 1. Clone and Configure

```bash
cd k8s-the-hard-way-aws

# Review and modify variables if needed
vim terraform/terraform.tfvars
```

### 2. Deploy Infrastructure

```bash
cd terraform

# Initialize OpenTofu
tofu init

# Review the plan
tofu plan

# Apply the configuration
tofu apply
```

### 3. Generate Ansible Inventory

```bash
# Make script executable
chmod +x scripts/generate-inventory.sh

# Generate inventory from Terraform outputs
./scripts/generate-inventory.sh
```

### 4. Install Ansible Requirements

```bash
# Install required Ansible collections
ansible-galaxy collection install community.crypto
```

### 5. Deploy Kubernetes

```bash
cd ansible

# Run the full deployment
ansible-playbook playbooks/site.yml

# Or run individual stages:
# ansible-playbook playbooks/certificates.yml
# ansible-playbook playbooks/etcd.yml
# ansible-playbook playbooks/controllers.yml
# ansible-playbook playbooks/workers.yml
# ansible-playbook playbooks/networking.yml
```

## Verification

### SSH Access

```bash
# SSH to bastion
ssh -i k8s-hard-way-key.pem ubuntu@<bastion-ip>

# SSH to control plane (through bastion)
ssh -J ubuntu@<bastion-ip> -i k8s-hard-way-key.pem ubuntu@<master-0-ip>
```

### Cluster Health

```bash
# On a control plane node
export KUBECONFIG=/etc/kubernetes/admin.kubeconfig

# Check cluster nodes
kubectl get nodes

# Check component status
kubectl get componentstatuses

# Check system pods
kubectl get pods -n kube-system
```

### etcd Cluster

```bash
# On a control plane node
ETCDCTL_API=3 etcdctl member list \
  --endpoints=https://127.0.0.1:2379 \
  --cacert=/etc/etcd/ca.crt \
  --cert=/etc/etcd/server.crt \
  --key=/etc/etcd/server.key
```

### Cilium

```bash
# Check Cilium status
cilium status

# Run connectivity test
cilium connectivity test
```

## Test Deployment

```bash
# Deploy nginx
kubectl run nginx --image=nginx

# Expose as NodePort
kubectl expose pod nginx --port=80 --type=NodePort

# Get the NodePort
kubectl get svc nginx

# Test from bastion
curl http://<worker-ip>:<nodeport>
```

## Cleanup

```bash
cd terraform
tofu destroy
```

## Directory Structure

```
k8s-the-hard-way-aws/
├── terraform/
│   ├── main.tf              # Provider config
│   ├── variables.tf         # Input variables
│   ├── terraform.tfvars     # Variable values
│   ├── vpc.tf               # VPC, subnets, IGW, NAT
│   ├── security-groups.tf   # Security group rules
│   ├── iam.tf               # IAM roles for nodes
│   ├── ec2.tf               # EC2 instances
│   ├── lb.tf                # Network Load Balancer
│   └── outputs.tf           # Output values
│
├── ansible/
│   ├── ansible.cfg          # Ansible configuration
│   ├── inventory/
│   │   └── hosts.yml        # Generated inventory
│   ├── group_vars/
│   │   ├── all.yml          # Global variables
│   │   ├── controllers.yml  # Control plane vars
│   │   └── workers.yml      # Worker node vars
│   ├── playbooks/
│   │   ├── site.yml         # Main playbook
│   │   ├── certificates.yml # PKI generation
│   │   ├── etcd.yml         # etcd cluster setup
│   │   ├── controllers.yml  # Control plane setup
│   │   ├── workers.yml      # Worker node setup
│   │   └── networking.yml   # Cilium CNI setup
│   └── roles/
│       ├── common/          # Base packages, configs
│       ├── certificates/    # PKI infrastructure
│       ├── etcd/            # etcd cluster
│       ├── kube-apiserver/  # API server
│       ├── kube-controller-manager/
│       ├── kube-scheduler/
│       ├── containerd/      # Container runtime
│       ├── kubelet/         # Node agent
│       ├── kube-proxy/      # Network proxy
│       └── cilium/          # CNI plugin
│
├── scripts/
│   └── generate-inventory.sh
│
└── README.md
```

## Security Features

- All nodes in private subnets (no public IPs)
- Bastion host for SSH access
- TLS everywhere (etcd, API server, kubelet)
- RBAC enabled
- Security groups with minimal required ports
- Encryption at rest for Kubernetes secrets

## Troubleshooting

### API Server Not Starting

Check logs:
```bash
journalctl -u kube-apiserver -f
```

### etcd Issues

Verify cluster:
```bash
ETCDCTL_API=3 etcdctl endpoint health \
  --endpoints=https://127.0.0.1:2379 \
  --cacert=/etc/etcd/ca.crt \
  --cert=/etc/etcd/server.crt \
  --key=/etc/etcd/server.key
```

### Node Not Ready

Check kubelet logs:
```bash
journalctl -u kubelet -f
```

### CNI Issues

Check Cilium:
```bash
cilium status
kubectl -n kube-system get pods -l k8s-app=cilium
```
