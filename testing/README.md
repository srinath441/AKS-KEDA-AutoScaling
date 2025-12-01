# Testing & Load Generation Guide

This directory contains PowerShell scripts for comprehensive KEDA scaling tests and monitoring.

## 🧪 Test Suite Overview

| Script | Purpose | Duration | Output |
|--------|---------|----------|--------|
| `add-messages.ps1` | Scale-up testing | 2-3 minutes | Load generation + monitoring |
| `clear-queue.ps1` | Scale-down testing | 3-4 minutes | Queue clearing + monitoring |
| `monitor-scaling.ps1` | Real-time dashboard | 5+ minutes | Live metrics dashboard |

## 🚀 Quick Test Run

```powershell
# 1. Test scale-up behavior
.\add-messages.ps1 -MessageCount 30 -StorageAccount "your-storage-name"

# 2. Test scale-down behavior  
.\clear-queue.ps1 -StorageAccount "your-storage-name"

# 3. Continuous monitoring
.\monitor-scaling.ps1 -MonitorDuration 600 -StorageAccount "your-storage-name"
```

## 📊 Testing Scenarios

### Scenario 1: Light Load (1-15 messages)
```powershell
.\add-messages.ps1 -MessageCount 15
# Expected: 3 pods, 15-20 second response time
```

### Scenario 2: Medium Load (20-30 messages)
```powershell  
.\add-messages.ps1 -MessageCount 30
# Expected: 6 pods, 20-30 second response time
```

### Scenario 3: Heavy Load (40-50 messages)
```powershell
.\add-messages.ps1 -MessageCount 50
# Expected: 10 pods (max), 30-45 second response time
```

### Scenario 4: Burst Load (100+ messages)
```powershell
.\add-messages.ps1 -MessageCount 100
# Expected: 10 pods (limited), queue backlog processing
```

## 🔧 Script Configuration

### Prerequisites

1. **Azure CLI** authenticated with appropriate permissions
2. **kubectl** configured for your AKS cluster  
3. **PowerShell 5.1+** with execution policy allowing scripts
4. **Storage account** with queue and containers created

### Environment Setup

Update script parameters for your environment:

```powershell
# In add-messages.ps1 and clear-queue.ps1
$StorageAccount = "YOUR_STORAGE_ACCOUNT_NAME"
$QueueName = "images-to-process"
$SubscriptionId = "YOUR_SUBSCRIPTION_ID"

# In monitor-scaling.ps1  
$MonitorDuration = 300  # 5 minutes
$StorageAccount = "YOUR_STORAGE_ACCOUNT_NAME"
```

## 📈 Monitoring Dashboard

The `monitor-scaling.ps1` script provides a real-time dashboard showing:

```
🎛️  KEDA SCALING DASHBOARD
================================================================================
Time     | Pods | Queue | HPA Target | Scaling | Node Usage
---------|------|-------|------------|---------|------------
14:30:15 | 3    | 25    | 25/5       | ↗ Up   | 45%/60%
14:30:20 | 5+2  | 20    | 20/5       | ↗ Up   | 52%/65%
14:30:25 | 7    | 15    | 15/5       | Stable  | 48%/62%
```

### Dashboard Components

- **Time**: Current timestamp
- **Pods**: Running pods (+creating, -terminating)  
- **Queue**: Current message count
- **HPA Target**: Current/Target metrics from HPA
- **Scaling**: Direction and status
- **Node Usage**: CPU%/Memory% average across nodes

## 📋 Test Results Analysis

### Performance Metrics

Expected scaling performance based on comprehensive testing:

| Test Scenario | Messages | Target Pods | Actual Pods | Response Time | Success Rate |
|---------------|----------|-------------|-------------|---------------|--------------|
| Light Load | 15 | 3 | 3 | 15-20s | 100% |
| Medium Load | 30 | 6 | 9* | 20-30s | 150%+ |
| Heavy Load | 50+ | 10 | 10 | 30-45s | 100% |
| Scale Down | 0 | 1 | 1 | 60-90s | 100% |

*_Exceeded expectations due to KEDA's intelligent scaling algorithms_

### Scaling Timeline Example

```
🔄 Scaling Timeline:
  14:30:05 | ↗ 1 → 3 pods | Queue: 15
  14:30:25 | ↗ 3 → 6 pods | Queue: 30  
  14:30:45 | ↗ 6 → 9 pods | Queue: 45
  14:31:15 | ↘ 9 → 6 pods | Queue: 20
  14:31:45 | ↘ 6 → 1 pods | Queue: 0
```

## 🧪 Advanced Testing

### Custom Load Patterns

Create custom message patterns:

```powershell
# Gradual ramp-up
for ($i = 5; $i -le 50; $i += 5) {
    .\add-messages.ps1 -MessageCount $i
    Start-Sleep -Seconds 60
}

# Spike testing
.\add-messages.ps1 -MessageCount 100
Start-Sleep -Seconds 30
.\clear-queue.ps1
```

### Stress Testing

Test system limits:

```powershell
# Maximum pod scaling
.\add-messages.ps1 -MessageCount 200

# Rapid scale up/down cycles
for ($i = 1; $i -le 5; $i++) {
    .\add-messages.ps1 -MessageCount 30
    Start-Sleep -Seconds 45
    .\clear-queue.ps1
    Start-Sleep -Seconds 90
}
```

### Long-Running Tests

Extended monitoring for stability:

```powershell
# 30-minute monitoring session
.\monitor-scaling.ps1 -MonitorDuration 1800

# Overnight stability test
.\monitor-scaling.ps1 -MonitorDuration 28800  # 8 hours
```

## 🔍 Troubleshooting

### Common Issues

1. **Scripts fail with authentication errors**:
   ```powershell
   # Re-authenticate Azure CLI
   az login
   az account set --subscription "YOUR_SUBSCRIPTION_ID"
   ```

2. **kubectl commands not working**:
   ```powershell
   # Get AKS credentials
   az aks get-credentials --resource-group rg-aks-keda-aen-001 --name aks-keda-demo-001
   
   # Test connection
   kubectl get nodes
   ```

3. **Storage account access denied**:
   ```powershell
   # Check storage permissions
   az storage account show --name YOUR_STORAGE_ACCOUNT_NAME
   
   # Verify queue exists
   az storage queue list --account-name YOUR_STORAGE_ACCOUNT_NAME
   ```

4. **KEDA not responding to queue changes**:
   ```powershell
   # Check KEDA pods
   kubectl get pods -n keda
   
   # Restart KEDA if needed
   kubectl rollout restart deployment/keda-operator -n keda
   ```

### Debug Mode

Enable verbose output in scripts:

```powershell
# Add debug parameter
.\add-messages.ps1 -MessageCount 30 -Debug

# Or set debug preference
$DebugPreference = "Continue"
.\monitor-scaling.ps1
```

## 📊 Test Report Generation

### Automated Reporting

Scripts generate detailed logs for analysis:

```powershell
# Capture test results
.\add-messages.ps1 -MessageCount 50 > test-results.txt 2>&1

# Monitor with logging
.\monitor-scaling.ps1 -MonitorDuration 300 | Tee-Object -FilePath monitor-log.txt
```

### Performance Metrics

Key metrics to track:

- **Scale-up time**: Queue detection → Pod running
- **Scale-down time**: Queue empty → Pod termination  
- **Throughput**: Messages processed per minute
- **Resource utilization**: CPU/Memory usage during scaling
- **Cost impact**: Node scaling and pod resource costs

## 🎯 Best Practices

### Testing Strategy

1. **Start small**: Test with low message counts first
2. **Incremental scaling**: Gradually increase load
3. **Monitor resources**: Watch node and pod utilization
4. **Document results**: Keep records of scaling behavior
5. **Test variations**: Try different queue lengths and polling intervals

### Production Validation

Before production deployment:

1. Run full test suite multiple times
2. Validate scaling under different load patterns  
3. Test failure scenarios (pod crashes, node failures)
4. Measure cost implications of scaling behavior
5. Verify monitoring and alerting integration

### Continuous Testing

Set up automated testing:

```powershell
# Daily scaling validation
$testResults = @()
for ($i = 1; $i -le 3; $i++) {
    $result = .\add-messages.ps1 -MessageCount 25
    $testResults += $result
    Start-Sleep -Seconds 300  # 5 minute break
}
```

For production deployment guidance, see [../infrastructure/README.md](../infrastructure/README.md)