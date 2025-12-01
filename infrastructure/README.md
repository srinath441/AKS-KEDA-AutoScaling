# Infrastructure Deployment Guide

This directory contains Terraform configuration for deploying a production-ready AKS cluster with KEDA event-driven autoscaling.

## 🏗️ Architecture

- **Private AKS Cluster** with Azure CNI Overlay networking
- **Multi-subnet VNet** with dedicated subnets for AKS, private endpoints, and jump servers
- **Azure Key Vault** with private endpoints and RBAC
- **Network Security Groups** with CNI Overlay-specific rules
- **Log Analytics** integration for monitoring and observability

## 🚀 Deployment Steps

### Prerequisites
- Azure CLI installed and authenticated
- Terraform >= 1.9.0
- Appropriate Azure subscription permissions

### 1. Configure Variables

Create a `terraform.tfvars` file with your specific values:

```hcl
# Basic Configuration
resource_group_location = "Australia East"
environment            = "demo"

# AKS Configuration
cluster_name           = "aks-keda-demo-001"
dns_prefix            = "aks-keda-demo"
kubernetes_version    = "1.32.5"

# Networking
vnet_address_space                       = ["10.140.0.0/16"]
aks_subnet_address_prefix               = ["10.140.1.0/26"]
private_endpoint_subnet_address_prefix  = ["10.140.2.0/24"]
jump_subnet_address_prefix              = ["10.140.3.0/24"]
pod_cidr                               = "10.244.0.0/16"

# Security
key_vault_name                         = "kv-aks-keda-001"
enable_key_vault_private_endpoint      = true

# Node Pools
system_node_vm_size    = "Standard_D2s_v3"
system_node_min_count  = 2
system_node_max_count  = 5

user_node_vm_size      = "Standard_D2s_v3"
user_node_min_count    = 2
user_node_max_count    = 10

# Optional: Firewall IP (if using Azure Firewall)
firewall_ip = "10.100.1.4"

# KEDA
enable_keda           = true
keda_namespace        = "keda"
keda_chart_version    = "2.16.0"
```

### 2. Initialize and Deploy

```bash
# Initialize Terraform
terraform init

# Review the deployment plan
terraform plan

# Apply the configuration
terraform apply -auto-approve
```

### 3. Post-Deployment Setup

After successful deployment:

1. **Get AKS credentials**:
   ```bash
   az aks get-credentials --resource-group rg-aks-keda-aen-001 --name aks-keda-demo-001
   ```

2. **Install KEDA** (if not already done via Terraform):
   ```bash
   helm repo add kedacore https://kedacore.github.io/charts
   helm repo update
   helm install keda kedacore/keda --namespace keda --create-namespace
   ```

3. **Verify deployment**:
   ```bash
   kubectl get nodes
   kubectl get namespaces
   kubectl get pods -n keda
   ```

## 📋 Resource Overview

### Created Resources

| Resource Type | Count | Purpose |
|---------------|-------|---------|
| Resource Groups | 2 | Network and AKS separation |
| Virtual Network | 1 | Private networking foundation |
| Subnets | 3 | AKS, Private Endpoints, Jump Server |
| AKS Cluster | 1 | Private Kubernetes cluster |
| Node Pools | 2 | System (critical) and User (apps) |
| Key Vault | 1 | Secrets and key management |
| Log Analytics | 1 | Monitoring and observability |
| NSG | 1 | Network security rules |
| Route Table | 1 | Firewall routing (optional) |

### Key Features

- ✅ **Private cluster** - No public API endpoint
- ✅ **Azure CNI Overlay** - Efficient IP utilization
- ✅ **Auto-scaling node pools** - Cost-effective scaling
- ✅ **RBAC integration** - Azure AD authentication
- ✅ **Private endpoints** - Enhanced security
- ✅ **Customer-managed keys** - Encryption compliance
- ✅ **Multi-zone deployment** - High availability

## 🔧 Customization

### Network Configuration

Modify the network settings in `terraform.tfvars`:
- Adjust VNet and subnet CIDR ranges
- Configure firewall integration
- Enable/disable private endpoints

### Security Settings

Update security configurations:
- Change Key Vault access policies
- Modify NSG rules
- Configure Azure AD integration

### Scaling Parameters

Adjust node pool settings:
- VM sizes and counts
- Auto-scaling ranges
- Node labels and taints

## 🚨 Important Notes

1. **Private Cluster**: Requires connectivity to manage the cluster (VPN, ExpressRoute, or jump server)
2. **DNS Management**: Consider centralized private DNS zones for production
3. **Cost Management**: Monitor auto-scaling to control costs
4. **Compliance**: Customer-managed keys require proper permissions

## 🔍 Troubleshooting

Common issues and solutions:

### Cannot connect to AKS cluster
- Verify private connectivity (VPN/ExpressRoute)
- Check NSG rules allow required traffic
- Ensure proper Azure AD permissions

### KEDA not working
- Verify KEDA pods are running: `kubectl get pods -n keda`
- Check ScaledObject configuration
- Validate storage account permissions

### Node scaling issues
- Review cluster autoscaler logs
- Check node pool configuration
- Verify subnet IP availability

## 🎯 Next Steps

After infrastructure deployment:

1. Deploy the application components from `../application/`
2. Run scaling tests using `../testing/` scripts
3. Configure monitoring and alerting
4. Set up CI/CD pipelines

For detailed application deployment, see [../application/README.md](../application/README.md)