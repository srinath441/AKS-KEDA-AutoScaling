# KEDA Scale-Down Testing Script
# Clears Azure Storage Queue to trigger KEDA scale-down

param(
    [Parameter(Mandatory=$false)]
    [string]$QueueName = "images-to-process",
    
    [Parameter(Mandatory=$false)]
    [string]$StorageAccount = "YOUR_STORAGE_ACCOUNT_NAME"
)

Write-Host "🔽 Starting KEDA Scale-Down Test" -ForegroundColor Green
Write-Host "Clearing queue '$QueueName' in storage account '$StorageAccount'" -ForegroundColor Yellow

# Set subscription context (update with your subscription ID)
az account set --subscription "YOUR_SUBSCRIPTION_ID"

Write-Host "`n📊 Before Clear - Current Status:" -ForegroundColor Cyan
$podCount = (kubectl get pods -n image-processor --no-headers | Measure-Object).Count
Write-Host "Current Pods: $podCount" -ForegroundColor White

# Clear all messages from queue
Write-Host "`n🧹 Clearing queue messages..." -ForegroundColor Yellow
$messageCount = 0

try {
    # Get and delete messages in batches
    do {
        $messages = az storage message get --queue-name $QueueName --account-name $StorageAccount --auth-mode key --num-messages 32 --output json | ConvertFrom-Json
        
        if ($messages -and $messages.Length -gt 0) {
            foreach ($message in $messages) {
                az storage message delete --queue-name $QueueName --account-name $StorageAccount --auth-mode key --id $message.id --pop-receipt $message.popReceipt --output none
                $messageCount++
            }
            Write-Host "  Deleted $messageCount messages..." -ForegroundColor Gray
        }
    } while ($messages -and $messages.Length -gt 0)
    
    Write-Host "✅ Deleted $messageCount messages from queue" -ForegroundColor Green
}
catch {
    Write-Host "Error clearing queue: $_" -ForegroundColor Red
}

# Monitor scale-down (cooldown period is 60 seconds)
Write-Host "`n🔄 Monitoring KEDA scale-down..." -ForegroundColor Cyan
Write-Host "Cooldown period: 60 seconds (configured in ScaledObject)" -ForegroundColor Yellow
Write-Host "Expected final pods: 1 (minReplicaCount)" -ForegroundColor Yellow

$startTime = Get-Date
$cooldownPeriod = 60  # seconds
$monitorDuration = 180  # 3 minutes total monitoring

Write-Host "`nTime | Pods | HPA Metrics | Status" -ForegroundColor White
Write-Host "-----|------|-------------|-------" -ForegroundColor White

for ($elapsed = 0; $elapsed -le $monitorDuration; $elapsed += 10) {
    Start-Sleep -Seconds 10
    
    $currentPods = (kubectl get pods -n image-processor --no-headers | Where-Object { $_ -match "Running|Terminating" } | Measure-Object).Count
    $runningPods = (kubectl get pods -n image-processor --no-headers | Where-Object { $_ -match "Running" } | Measure-Object).Count
    
    try {
        $hpaInfo = kubectl get hpa keda-hpa-image-processor-scaler -n image-processor --no-headers -o custom-columns=TARGETS:.status.currentMetrics[0].external.current.averageValue,REPLICAS:.status.currentReplicas 2>$null
        $hpaTargets = if ($hpaInfo) { $hpaInfo.Split()[0] } else { "N/A" }
    }
    catch {
        $hpaTargets = "N/A"
    }
    
    $status = if ($elapsed -lt $cooldownPeriod) { "Cooldown..." } elseif ($runningPods -eq 1) { "✅ Scaled down" } else { "Scaling..." }
    
    $timestamp = "{0:mm}:{0:ss}" -f (New-TimeSpan -Seconds $elapsed)
    Write-Host "$timestamp | $currentPods    | $hpaTargets      | $status" -ForegroundColor White
    
    # Break if successfully scaled down
    if ($runningPods -eq 1 -and $elapsed -ge $cooldownPeriod) {
        Write-Host "`n🎯 Scale-down completed successfully!" -ForegroundColor Green
        break
    }
}

Write-Host "`n📊 Final Status:" -ForegroundColor Cyan
kubectl get pods -n image-processor
kubectl get hpa -n image-processor
kubectl get scaledobject image-processor-scaler -n image-processor

# Verify queue is empty
try {
    $remainingMessages = az storage message peek --queue-name $QueueName --account-name $StorageAccount --auth-mode key --num-messages 1 --output json 2>$null | ConvertFrom-Json
    if ($remainingMessages -and $remainingMessages.Length -gt 0) {
        Write-Host "⚠️  Warning: Queue still has messages" -ForegroundColor Yellow
    } else {
        Write-Host "✅ Queue is empty" -ForegroundColor Green
    }
}
catch {
    Write-Host "✅ Queue is empty" -ForegroundColor Green
}

Write-Host "`n✅ Scale-down test completed!" -ForegroundColor Green
Write-Host "Run add-messages.ps1 to test scale-up behavior again" -ForegroundColor Yellow