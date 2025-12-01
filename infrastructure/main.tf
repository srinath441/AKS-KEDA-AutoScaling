# ============================================================
# CONFIGURATION FOR AKS WITH KEDA
# Private AKS Cluster with Event-Driven Autoscaling
# ============================================================
#
# 📋 TABLE OF CONTENTS
# ============================================================
# 1. DATA SOURCES                     - Line ~20
# 2. RESOURCE GROUPS                  - Line ~30
# 3. ROUTE TABLES                     - Line ~60
# 4. NETWORK SECURITY GROUPS          - Line ~110
# 5. VIRTUAL NETWORKS                 - Line ~200
# 6. LOG ANALYTICS WORKSPACE          - Line ~240
# 7. AKS CLUSTER (PRIVATE)            - Line ~270
# 8. KEDA INSTALLATION                - Line ~400
# ============================================================

# ============================================================
# DATA SOURCES
# ============================================================

# Get current Azure configuration
data "azurerm_client_config" "current" {}

# ============================================================
# RESOURCE GROUPS
# ============================================================

# Networking Resource Group
resource "azurerm_resource_group" "rg_network" {
  name     = "rg-net-keda-aen-001"
  location = var.resource_group_location

  tags = merge(var.tags, {
    Environment = var.environment
    Purpose     = "Networking"
  })
}

# AKS Cluster Resource Group
resource "azurerm_resource_group" "rg_aks" {
  name     = "rg-aks-keda-aen-001"
  location = var.resource_group_location

  tags = merge(var.tags, {
    Environment = var.environment
    Purpose     = "AKS-KEDA"
  })
}

# ============================================================
# ROUTE TABLES - AZURE FIREWALL CONFIGURATION
# ============================================================

# Route Table pointing to Azure Firewall
resource "azurerm_route_table" "aks_firewall_rt" {
  name                          = "rt-aks-keda-firewall"
  location                      = azurerm_resource_group.rg_network.location
  resource_group_name           = azurerm_resource_group.rg_network.name
  bgp_route_propagation_enabled = false

  route {
    name                   = "firewall-route"
    address_prefix         = "0.0.0.0/0"
    next_hop_type          = "VirtualAppliance"
    next_hop_in_ip_address = var.firewall_ip
  }

  tags = merge(var.tags, {
    Environment = var.environment
    Purpose     = "Firewall-Routing"
  })

  depends_on = [azurerm_resource_group.rg_network]
}

# ============================================================
# NETWORK SECURITY GROUPS
# ============================================================

# Network Security Group for AKS with Azure CNI Overlay requirements
resource "azurerm_network_security_group" "aks_nsg" {
  name                = "nsg-aks-keda"
  location            = azurerm_resource_group.rg_network.location
  resource_group_name = azurerm_resource_group.rg_network.name

  # Rule 1: Allow traffic from node CIDR to node CIDR (all ports and protocols)
  security_rule {
    name                       = "AllowNodeToNode"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = var.aks_subnet_address_prefix[0]
    destination_address_prefix = var.aks_subnet_address_prefix[0]
  }

  # Rule 2: Allow traffic from node CIDR to pod CIDR (for service traffic routing)
  security_rule {
    name                       = "AllowNodeToPod"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = var.aks_subnet_address_prefix[0]
    destination_address_prefix = var.pod_cidr
  }

  # Rule 3: Allow traffic from pod CIDR to pod CIDR (for pod to pod and DNS)
  security_rule {
    name                       = "AllowPodToPod"
    priority                   = 120
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = var.pod_cidr
    destination_address_prefix = var.pod_cidr
  }

  # Rule 4: Allow pod to node traffic
  security_rule {
    name                       = "AllowPodToNode"
    priority                   = 130
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = var.pod_cidr
    destination_address_prefix = var.aks_subnet_address_prefix[0]
  }

  # Allow all outbound traffic (SNAT to node IP for external traffic)
  security_rule {
    name                       = "AllowAllOutbound"
    priority                   = 100
    direction                  = "Outbound"
    access                     = "Allow"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  tags = merge(var.tags, {
    Environment = var.environment
    Purpose     = "AKS-Security-CNI-Overlay"
  })

  depends_on = [azurerm_resource_group.rg_network]
}

# ============================================================
# VIRTUAL NETWORKS
# ============================================================

# Virtual Network for AKS
resource "azurerm_virtual_network" "vnet" {
  name                = "vnet-aks-keda-001"
  location            = azurerm_resource_group.rg_network.location
  resource_group_name = azurerm_resource_group.rg_network.name
  address_space       = var.vnet_address_space

  tags = merge(var.tags, {
    Environment = var.environment
    Purpose     = "AKS-Networking"
  })

  depends_on = [azurerm_resource_group.rg_network]
}

# AKS Subnet
resource "azurerm_subnet" "aks_subnet" {
  name                 = "snet-aks-keda-001"
  resource_group_name  = azurerm_resource_group.rg_network.name
  virtual_network_name = azurerm_virtual_network.vnet.name
  address_prefixes     = var.aks_subnet_address_prefix

  depends_on = [azurerm_virtual_network.vnet]
}

# Private Endpoint Subnet
resource "azurerm_subnet" "private_endpoint_subnet" {
  name                 = "snet-privateendpoint-keda-002"
  resource_group_name  = azurerm_resource_group.rg_network.name
  virtual_network_name = azurerm_virtual_network.vnet.name
  address_prefixes     = var.private_endpoint_subnet_address_prefix

  depends_on = [azurerm_virtual_network.vnet]
}

# Jump Server Subnet
resource "azurerm_subnet" "jump_subnet" {
  name                 = "snet-jump-keda-003"
  resource_group_name  = azurerm_resource_group.rg_network.name
  virtual_network_name = azurerm_virtual_network.vnet.name
  address_prefixes     = var.jump_subnet_address_prefix

  depends_on = [azurerm_virtual_network.vnet]
}

# Associate NSG with AKS Subnet
resource "azurerm_subnet_network_security_group_association" "aks_nsg_assoc" {
  subnet_id                 = azurerm_subnet.aks_subnet.id
  network_security_group_id = azurerm_network_security_group.aks_nsg.id

  depends_on = [
    azurerm_subnet.aks_subnet,
    azurerm_network_security_group.aks_nsg
  ]
}

# Associate Route Table with AKS Subnet
resource "azurerm_subnet_route_table_association" "aks_rt_assoc" {
  subnet_id      = azurerm_subnet.aks_subnet.id
  route_table_id = azurerm_route_table.aks_firewall_rt.id

  depends_on = [
    azurerm_subnet.aks_subnet,
    azurerm_route_table.aks_firewall_rt
  ]
}

# ============================================================
# LOG ANALYTICS WORKSPACE
# ============================================================

# Log Analytics Workspace for AKS monitoring
resource "azurerm_log_analytics_workspace" "law" {
  name                = "law-aks-keda-001"
  location            = azurerm_resource_group.rg_aks.location
  resource_group_name = azurerm_resource_group.rg_aks.name
  sku                 = "PerGB2018"
  retention_in_days   = var.log_analytics_retention_days

  tags = merge(var.tags, {
    Environment = var.environment
    Purpose     = "AKS-Monitoring"
  })

  depends_on = [azurerm_resource_group.rg_aks]
}

# ============================================================
# AZURE KEY VAULT
# ============================================================

# Key Vault for secrets management
resource "azurerm_key_vault" "kv" {
  name                        = var.key_vault_name
  location                    = azurerm_resource_group.rg_aks.location
  resource_group_name         = azurerm_resource_group.rg_aks.name
  tenant_id                   = data.azurerm_client_config.current.tenant_id
  sku_name                    = var.key_vault_sku
  soft_delete_retention_days  = 7
  purge_protection_enabled    = true
  rbac_authorization_enabled  = true
  public_network_access_enabled = var.enable_key_vault_private_endpoint ? false : true

  network_acls {
    bypass         = "AzureServices"
    default_action = var.enable_key_vault_private_endpoint ? "Deny" : "Allow"
  }

  tags = merge(var.tags, {
    Environment = var.environment
    Purpose     = "Secrets-Management"
  })

  depends_on = [azurerm_resource_group.rg_aks]
}

# Private Endpoint for Key Vault
resource "azurerm_private_endpoint" "kv_pe" {
  count               = var.enable_key_vault_private_endpoint ? 1 : 0
  name                = "pe-${var.key_vault_name}"
  location            = azurerm_resource_group.rg_network.location
  resource_group_name = azurerm_resource_group.rg_network.name
  subnet_id           = azurerm_subnet.private_endpoint_subnet.id

  private_service_connection {
    name                           = "psc-${var.key_vault_name}"
    private_connection_resource_id = azurerm_key_vault.kv.id
    subresource_names              = ["vault"]
    is_manual_connection           = false
  }

  tags = merge(var.tags, {
    Environment = var.environment
    Purpose     = "KeyVault-PrivateEndpoint"
  })

  depends_on = [
    azurerm_key_vault.kv,
    azurerm_subnet.private_endpoint_subnet
  ]
}

# Grant AKS managed identity access to Key Vault
resource "azurerm_role_assignment" "aks_kv_secrets_user" {
  scope                = azurerm_key_vault.kv.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_kubernetes_cluster.aks_keda.key_vault_secrets_provider[0].secret_identity[0].object_id

  depends_on = [
    azurerm_kubernetes_cluster.aks_keda,
    azurerm_key_vault.kv
  ]
}

# Grant current user admin access to Key Vault
resource "azurerm_role_assignment" "current_user_kv_admin" {
  scope                = azurerm_key_vault.kv.id
  role_definition_name = "Key Vault Administrator"
  principal_id         = data.azurerm_client_config.current.object_id

  depends_on = [azurerm_key_vault.kv]
}

# ============================================================
# AKS CLUSTER - PRIVATE WITH AUTOSCALING
# ============================================================

resource "azurerm_kubernetes_cluster" "aks_keda" {
  name                = var.cluster_name
  location            = azurerm_resource_group.rg_aks.location
  resource_group_name = azurerm_resource_group.rg_aks.name
  dns_prefix          = var.dns_prefix
  kubernetes_version  = var.kubernetes_version

  # Private cluster configuration
  private_cluster_enabled = true
  private_dns_zone_id     = "System"

  # Disable local accounts - use Azure AD only
  local_account_disabled = false # Set to true after setting up Azure AD integration

  # System-assigned managed identity
  identity {
    type = "SystemAssigned"
  }

  # Network configuration with Azure CNI Overlay and pod CIDR
  network_profile {
    network_plugin      = "azure"
    network_plugin_mode = "overlay"
    network_policy      = "azure"
    load_balancer_sku   = "standard"
    pod_cidr            = var.pod_cidr
  }

  # Default system node pool with autoscaling
  default_node_pool {
    name                         = var.system_node_pool_name
    vm_size                      = var.system_node_vm_size
    vnet_subnet_id               = azurerm_subnet.aks_subnet.id
    zones                        = ["1", "2", "3"]
    auto_scaling_enabled         = true
    min_count                    = var.system_node_min_count
    max_count                    = var.system_node_max_count
    node_count                   = var.system_node_count
    only_critical_addons_enabled = true
    os_disk_size_gb              = 128
    os_disk_type                 = "Managed"
    type                         = "VirtualMachineScaleSets"

    upgrade_settings {
      drain_timeout_in_minutes      = 0
      max_surge                     = "10%"
      node_soak_duration_in_minutes = 0
    }

    node_labels = {
      "nodepool-type" = "system"
      "environment"   = var.environment
    }
  }

  # Azure AD integration
  azure_active_directory_role_based_access_control {
    azure_rbac_enabled = true
    tenant_id          = data.azurerm_client_config.current.tenant_id
  }

  # OIDC Issuer for workload identity
  oidc_issuer_enabled = true

  # Workload Identity
  workload_identity_enabled = true

  # Microsoft Defender for Containers
  microsoft_defender {
    log_analytics_workspace_id = azurerm_log_analytics_workspace.law.id
  }

  # Container Insights (OMS Agent)
  oms_agent {
    log_analytics_workspace_id = azurerm_log_analytics_workspace.law.id
  }

  # Key Vault Secrets Provider
  key_vault_secrets_provider {
    secret_rotation_enabled  = true
    secret_rotation_interval = "2m"
  }

  # Image Cleaner
  image_cleaner_enabled        = true
  image_cleaner_interval_hours = 168 # Weekly cleanup

  # Auto-upgrade configuration
  automatic_upgrade_channel = "stable"

  # Maintenance window
  maintenance_window {
    allowed {
      day   = "Sunday"
      hours = [0, 1, 2, 3]
    }
  }

  tags = merge(var.tags, {
    Environment = var.environment
    Purpose     = "AKS-KEDA"
  })

  depends_on = [
    azurerm_resource_group.rg_aks,
    azurerm_subnet.aks_subnet,
    azurerm_log_analytics_workspace.law,
    azurerm_subnet_network_security_group_association.aks_nsg_assoc,
    azurerm_subnet_route_table_association.aks_rt_assoc
  ]
}

# User Node Pool with Autoscaling
resource "azurerm_kubernetes_cluster_node_pool" "user_pool" {
  name                  = var.user_node_pool_name
  kubernetes_cluster_id = azurerm_kubernetes_cluster.aks_keda.id
  vm_size              = var.user_node_vm_size
  vnet_subnet_id       = azurerm_subnet.aks_subnet.id
  zones                = ["1", "2", "3"]
  auto_scaling_enabled = true
  min_count            = var.user_node_min_count
  max_count            = var.user_node_max_count
  node_count           = var.user_node_count
  os_disk_size_gb       = 128
  os_disk_type          = "Managed"
  mode                  = "User"

  upgrade_settings {
    drain_timeout_in_minutes      = 0
    max_surge                     = "10%"
    node_soak_duration_in_minutes = 0
  }

  node_labels = {
    "nodepool-type" = "user"
    "environment"   = var.environment
    "workload"      = "applications"
  }

  tags = merge(var.tags, {
    Environment = var.environment
    Purpose     = "User-Workloads"
  })

  depends_on = [azurerm_kubernetes_cluster.aks_keda]
}

# ============================================================
# KEDA INSTALLATION (Kubernetes Event-driven Autoscaling)
# ============================================================
# Note: KEDA will be installed using kubectl/helm commands after cluster creation

# Create a marker file to indicate KEDA should be installed
resource "null_resource" "keda_install_instructions" {
  count = var.enable_keda ? 1 : 0

  provisioner "local-exec" {
    command = "Write-Host 'KEDA Installation Required: After cluster is ready, run the following commands:'; Write-Host '1. az aks get-credentials --resource-group ${azurerm_resource_group.rg_aks.name} --name ${azurerm_kubernetes_cluster.aks_keda.name}'; Write-Host '2. helm repo add kedacore https://kedacore.github.io/charts'; Write-Host '3. helm repo update'; Write-Host '4. helm install keda kedacore/keda --namespace ${var.keda_namespace} --create-namespace --version ${var.keda_chart_version}'"
    interpreter = ["PowerShell", "-Command"]
  }

  depends_on = [azurerm_kubernetes_cluster.aks_keda]
}