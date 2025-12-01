# Application Deployment Guide

This directory contains Kubernetes manifests and deployment configurations for the KEDA-enabled image processor application.

## 🚀 Quick Deploy

```bash
# Create namespace
kubectl create namespace image-processor

# Create storage secret (update connection string)
kubectl create secret generic azure-storage-secret \
  --namespace image-processor \
  --from-literal=connection-string="YOUR_STORAGE_CONNECTION_STRING"

# Deploy application with KEDA scaling
kubectl apply -f keda-image-processor.yaml
```

## 🏗️ Application Components

### 1. Image Processor Deployment
- **Container**: Azure CLI with image processing simulation
- **Resources**: 256Mi memory, 250m CPU requests
- **Scaling**: Managed by KEDA (1-10 replicas)

### 2. KEDA Configuration
- **ScaledObject**: Monitors Azure Storage Queue
- **TriggerAuthentication**: Uses connection string from secret
- **Scaling Parameters**:
  - Queue threshold: 5 messages per pod
  - Polling interval: 10 seconds
  - Cooldown period: 60 seconds

### 3. Service (Optional)
- Exposes application for monitoring/debugging
- Port 80 → 8080 mapping

## ⚙️ Configuration

### Required Setup

1. **Storage Account**:
   ```bash
   # Create storage account (if not exists)
   az storage account create \
     --name YOUR_STORAGE_ACCOUNT_NAME \
     --resource-group YOUR_RESOURCE_GROUP \
     --location australiaeast \
     --sku Standard_LRS
   
   # Create queue
   az storage queue create \
     --name images-to-process \
     --account-name YOUR_STORAGE_ACCOUNT_NAME
   
   # Create containers
   az storage container create \
     --name images \
     --account-name YOUR_STORAGE_ACCOUNT_NAME
   
   az storage container create \
     --name processed-images \
     --account-name YOUR_STORAGE_ACCOUNT_NAME
   ```

2. **Connection String Secret**:
   ```bash
   # Get connection string
   STORAGE_CONNECTION=$(az storage account show-connection-string \
     --name YOUR_STORAGE_ACCOUNT_NAME \
     --resource-group YOUR_RESOURCE_GROUP \
     --query connectionString -o tsv)
   
   # Create Kubernetes secret
   kubectl create secret generic azure-storage-secret \
     --namespace image-processor \
     --from-literal=connection-string="$STORAGE_CONNECTION"
   ```

### Customization

Update `keda-image-processor.yaml` for your environment:

```yaml
# Update storage account name
accountName: YOUR_STORAGE_ACCOUNT_NAME

# Adjust scaling parameters
queueLength: "5"        # Messages per pod
minReplicaCount: 1      # Minimum pods
maxReplicaCount: 10     # Maximum pods
pollingInterval: 10     # Check frequency (seconds)
cooldownPeriod: 60      # Scale-down delay (seconds)
```

## 📊 Monitoring

### Check Deployment Status
```bash
# View all resources
kubectl get all -n image-processor

# Check KEDA objects
kubectl get scaledobject -n image-processor
kubectl get hpa -n image-processor

# View logs
kubectl logs -n image-processor -l app=image-processor -f
```

### Scaling Metrics
```bash
# Check current scaling
kubectl describe scaledobject image-processor-scaler -n image-processor

# View HPA status
kubectl get hpa keda-hpa-image-processor-scaler -n image-processor

# Monitor pod scaling
watch kubectl get pods -n image-processor
```

## 🧪 Testing

Use the testing scripts to validate scaling behavior:

```bash
# Add messages to trigger scale-up
../testing/add-messages.ps1 -MessageCount 30

# Clear queue to trigger scale-down  
../testing/clear-queue.ps1

# Real-time monitoring dashboard
../testing/monitor-scaling.ps1
```

### Expected Behavior

| Queue Messages | Expected Pods | Scale Time |
|----------------|---------------|------------|
| 0-4 | 1 | Baseline |
| 5-9 | 2 | ~20 seconds |
| 10-24 | 3-5 | ~30 seconds |
| 25-49 | 6-10 | ~45 seconds |
| 50+ | 10 (max) | ~60 seconds |

## 🔧 Troubleshooting

### Common Issues

1. **Pods not scaling**:
   ```bash
   # Check KEDA pods
   kubectl get pods -n keda
   
   # View ScaledObject events
   kubectl describe scaledobject image-processor-scaler -n image-processor
   
   # Check storage secret
   kubectl get secret azure-storage-secret -n image-processor -o yaml
   ```

2. **Authentication errors**:
   ```bash
   # Verify connection string format
   kubectl get secret azure-storage-secret -n image-processor -o jsonpath='{.data.connection-string}' | base64 -d
   
   # Test storage access
   az storage queue metadata show --name images-to-process --account-name YOUR_STORAGE_ACCOUNT_NAME
   ```

3. **Scaling too slow/fast**:
   ```bash
   # Adjust polling interval and queue length
   kubectl edit scaledobject image-processor-scaler -n image-processor
   ```

### Debug Commands

```bash
# KEDA operator logs
kubectl logs -n keda -l app=keda-operator -f

# Metrics server logs
kubectl logs -n keda -l app=keda-metrics-apiserver -f

# HPA debugging
kubectl describe hpa keda-hpa-image-processor-scaler -n image-processor
```

## 🎯 Production Considerations

### Security
- Use Azure Key Vault for connection strings (CSI driver)
- Implement network policies
- Configure pod security standards
- Enable audit logging

### Performance
- Adjust resource requests/limits based on workload
- Configure horizontal pod autoscaler settings
- Monitor queue processing rates
- Implement circuit breakers

### Reliability
- Add liveness/readiness probes
- Configure pod disruption budgets
- Implement graceful shutdown handling
- Set up dead letter queues

### Cost Optimization
- Fine-tune scaling parameters
- Use spot instances for user node pools
- Implement cluster autoscaler
- Monitor resource utilization

## 📈 Scaling Configuration Examples

### High-Frequency Processing
```yaml
pollingInterval: 5      # Check every 5 seconds
queueLength: "3"        # 3 messages per pod
cooldownPeriod: 30      # Quick scale-down
maxReplicaCount: 20     # Allow more pods
```

### Cost-Optimized
```yaml
pollingInterval: 30     # Less frequent checks
queueLength: "10"       # More messages per pod
cooldownPeriod: 180     # Slower scale-down
maxReplicaCount: 5      # Limit max pods
```

### Batch Processing
```yaml
queueLength: "50"       # Process larger batches
minReplicaCount: 0      # Scale to zero when idle
cooldownPeriod: 300     # Long cooldown period
```

For load testing and monitoring, see [../testing/README.md](../testing/README.md)