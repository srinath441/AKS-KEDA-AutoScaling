# KEDA Queue Load Testing Script
# Adds multiple messages to Azure Storage Queue to trigger KEDA scaling

param(
    [Parameter(Mandatory=$false)]
    [int]$MessageCount = 25,
    
    [Parameter(Mandatory=$false)]
    [string]$QueueName = "images-to-process",
    
    [Parameter(Mandatory=$false)]
    [string]$StorageAccount = "YOUR_STORAGE_ACCOUNT_NAME"
)

Write-Host "🚀 Starting KEDA Load Test" -ForegroundColor Green
Write-Host "Target: $MessageCount messages to queue '$QueueName'" -ForegroundColor Yellow
Write-Host "Storage Account: $StorageAccount" -ForegroundColor Yellow

# Set subscription context (update with your subscription ID)
az account set --subscription "YOUR_SUBSCRIPTION_ID"

Write-Host "`n📊 Before Test - Current Status:" -ForegroundColor Cyan
$podCount = (kubectl get pods -n image-processor --no-headers | Measure-Object).Count
Write-Host "Current Pods: $podCount" -ForegroundColor White

# Add messages to queue
Write-Host "`n📝 Adding $MessageCount messages to queue..." -ForegroundColor Yellow
$startTime = Get-Date

for ($i = 1; $i -le $MessageCount; $i++) {
    $messageContent = @{
        imageId = "IMG-$(Get-Date -Format 'yyyyMMdd')-$($i.ToString().PadLeft(4,'0'))"
        fileName = "image-$i.jpg"
        uploadTime = (Get-Date -Format "yyyy-MM-ddTHH:mm:ssZ")
        processType = "resize-watermark"
        priority = if ($i % 5 -eq 0) { "high" } else { "normal" }
    } | ConvertTo-Json -Compress

    try {
        az storage message put --queue-name $QueueName --content $messageContent --account-name $StorageAccount --auth-mode key --output none
        if ($i % 10 -eq 0) {
            Write-Host "  Added $i messages..." -ForegroundColor Gray
        }
    }
    catch {
        Write-Host "Error adding message $i : $_" -ForegroundColor Red
    }
}

$endTime = Get-Date
$duration = ($endTime - $startTime).TotalSeconds

Write-Host "✅ Added $MessageCount messages in $([math]::Round($duration, 2)) seconds" -ForegroundColor Green

# Monitor scaling
Write-Host "`n🔄 Monitoring KEDA scaling (next 2 minutes)..." -ForegroundColor Cyan
Write-Host "Expected pods: $([math]::Ceiling($MessageCount / 5)) (based on 5 messages per pod)" -ForegroundColor Yellow

for ($i = 1; $i -le 24; $i++) {  # Monitor for 2 minutes (24 x 5 seconds)
    Start-Sleep -Seconds 5
    
    $currentPods = (kubectl get pods -n image-processor --no-headers | Where-Object { $_ -match "Running|ContainerCreating" } | Measure-Object).Count
    $hpaMetrics = kubectl get hpa keda-hpa-image-processor-scaler -n image-processor --no-headers
    $timestamp = Get-Date -Format "HH:mm:ss"
    
    Write-Host "[$timestamp] Pods: $currentPods | HPA: $($hpaMetrics.Split()[2])" -ForegroundColor White
    
    # Check if scaling is complete
    $expectedPods = [math]::Min([math]::Ceiling($MessageCount / 5), 10)  # Max 10 pods
    if ($currentPods -eq $expectedPods) {
        Write-Host "🎯 Target scaling achieved! ($currentPods pods)" -ForegroundColor Green
        break
    }
}

Write-Host "`n📊 Final Status:" -ForegroundColor Cyan
kubectl get pods -n image-processor
kubectl get hpa -n image-processor
kubectl get scaledobject image-processor-scaler -n image-processor

Write-Host "`n✅ Load test completed!" -ForegroundColor Green
Write-Host "Run 'clear-queue.ps1' to test scale-down behavior" -ForegroundColor Yellow