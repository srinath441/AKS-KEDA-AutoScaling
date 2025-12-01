# KEDA Monitoring & Dashboard Script
# Provides real-time monitoring of KEDA scaling behavior

param(
    [Parameter(Mandatory=$false)]
    [int]$MonitorDuration = 300,  # 5 minutes default
    
    [Parameter(Mandatory=$false)]
    [string]$StorageAccount = "YOUR_STORAGE_ACCOUNT_NAME",
    
    [Parameter(Mandatory=$false)]
    [string]$QueueName = "images-to-process"
)

Write-Host "📊 KEDA Real-Time Monitoring Dashboard" -ForegroundColor Green
Write-Host "Monitoring for $MonitorDuration seconds ($(($MonitorDuration/60).ToString('F1')) minutes)" -ForegroundColor Yellow
Write-Host "Press Ctrl+C to stop monitoring" -ForegroundColor Gray

# Set subscription context (update with your subscription ID)
az account set --subscription "YOUR_SUBSCRIPTION_ID"

# Initialize monitoring
$startTime = Get-Date
$monitoringData = @()

# Display header
Clear-Host
Write-Host "🎛️  KEDA SCALING DASHBOARD" -ForegroundColor Green -BackgroundColor Black
Write-Host "=" * 80 -ForegroundColor Gray
Write-Host "Time     | Pods | Queue | HPA Target | Scaling | Node Usage" -ForegroundColor White
Write-Host "---------|------|-------|------------|---------|------------" -ForegroundColor Gray

try {
    for ($elapsed = 0; $elapsed -le $MonitorDuration; $elapsed += 5) {
        $currentTime = Get-Date
        $timestamp = $currentTime.ToString("HH:mm:ss")
        
        # Get pod information
        $allPods = kubectl get pods -n image-processor --no-headers 2>$null
        $runningPods = ($allPods | Where-Object { $_ -match "Running" } | Measure-Object).Count
        $creatingPods = ($allPods | Where-Object { $_ -match "ContainerCreating" } | Measure-Object).Count
        $terminatingPods = ($allPods | Where-Object { $_ -match "Terminating" } | Measure-Object).Count
        
        $podStatus = "$runningPods"
        if ($creatingPods -gt 0) { $podStatus += "+$creatingPods" }
        if ($terminatingPods -gt 0) { $podStatus += "-$terminatingPods" }
        
        # Get queue depth
        try {
            $queueDepth = az storage queue metadata show --name $QueueName --account-name $StorageAccount --auth-mode key --query approximateMessageCount -o tsv 2>$null
            if (-not $queueDepth) { $queueDepth = "0" }
        }
        catch {
            $queueDepth = "?"
        }
        
        # Get HPA information
        try {
            $hpaData = kubectl get hpa keda-hpa-image-processor-scaler -n image-processor -o json 2>$null | ConvertFrom-Json
            if ($hpaData -and $hpaData.status.currentMetrics) {
                $currentMetric = $hpaData.status.currentMetrics[0].external.current.averageValue
                $targetMetric = $hpaData.spec.metrics[0].external.target.averageValue
                $hpaTarget = "$currentMetric/$targetMetric"
            } else {
                $hpaTarget = "N/A"
            }
        }
        catch {
            $hpaTarget = "N/A"
        }
        
        # Determine scaling direction
        $scalingStatus = "Stable"
        if ($creatingPods -gt 0) { $scalingStatus = "↗ Up" }
        elseif ($terminatingPods -gt 0) { $scalingStatus = "↘ Down" }
        elseif ([int]$queueDepth -gt ($runningPods * 5)) { $scalingStatus = "⏳ Pending" }
        
        # Get node usage
        try {
            $nodeData = kubectl top nodes --no-headers 2>$null
            if ($nodeData) {
                $avgCpu = ($nodeData | ForEach-Object { ($_.Split()[1] -replace '%','') } | Measure-Object -Average).Average
                $avgMemory = ($nodeData | ForEach-Object { ($_.Split()[2] -replace '%','') } | Measure-Object -Average).Average
                $nodeUsage = "$([math]::Round($avgCpu,0))%/$([math]::Round($avgMemory,0))%"
            } else {
                $nodeUsage = "N/A"
            }
        }
        catch {
            $nodeUsage = "N/A"
        }
        
        # Display current status
        $line = "$timestamp | $($podStatus.PadRight(4)) | $($queueDepth.PadRight(5)) | $($hpaTarget.PadRight(10)) | $($scalingStatus.PadRight(7)) | $nodeUsage"
        Write-Host $line -ForegroundColor White
        
        # Store data for summary
        $monitoringData += [PSCustomObject]@{
            Timestamp = $currentTime
            RunningPods = $runningPods
            QueueDepth = [int]$queueDepth
            ScalingStatus = $scalingStatus
            HpaTarget = $hpaTarget
        }
        
        Start-Sleep -Seconds 5
    }
}
catch {
    Write-Host "`n⚠️  Monitoring interrupted" -ForegroundColor Yellow
}

# Display summary
Write-Host "`n" + "=" * 80 -ForegroundColor Gray
Write-Host "📈 MONITORING SUMMARY" -ForegroundColor Green
Write-Host "Duration: $((((Get-Date) - $startTime).TotalMinutes).ToString('F1')) minutes" -ForegroundColor White

if ($monitoringData.Count -gt 0) {
    $maxPods = ($monitoringData.RunningPods | Measure-Object -Maximum).Maximum
    $minPods = ($monitoringData.RunningPods | Measure-Object -Minimum).Minimum
    $maxQueue = ($monitoringData.QueueDepth | Measure-Object -Maximum).Maximum
    $avgQueue = ($monitoringData.QueueDepth | Measure-Object -Average).Average
    $scalingEvents = ($monitoringData | Where-Object { $_.ScalingStatus -ne "Stable" } | Measure-Object).Count
    
    Write-Host "Pod Range: $minPods - $maxPods pods" -ForegroundColor White
    Write-Host "Queue Peak: $maxQueue messages (avg: $([math]::Round($avgQueue,1)))" -ForegroundColor White
    Write-Host "Scaling Events: $scalingEvents" -ForegroundColor White
    
    # Show scaling timeline
    if ($scalingEvents -gt 0) {
        Write-Host "`n🔄 Scaling Timeline:" -ForegroundColor Cyan
        $previousPods = $monitoringData[0].RunningPods
        foreach ($data in $monitoringData) {
            if ($data.RunningPods -ne $previousPods) {
                $direction = if ($data.RunningPods -gt $previousPods) { "↗" } else { "↘" }
                Write-Host "  $($data.Timestamp.ToString('HH:mm:ss')) | $direction $previousPods → $($data.RunningPods) pods | Queue: $($data.QueueDepth)" -ForegroundColor Yellow
                $previousPods = $data.RunningPods
            }
        }
    }
}

Write-Host "`n📊 Current Final Status:" -ForegroundColor Cyan
kubectl get pods -n image-processor
kubectl get hpa -n image-processor
kubectl get scaledobject image-processor-scaler -n image-processor

Write-Host "`n✅ Monitoring completed!" -ForegroundColor Green