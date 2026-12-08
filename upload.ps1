$ErrorActionPreference = 'Stop'

function Send-FileChunks {
    param(
        [string]$inputFile,
        [string]$remoteFileB64
    )
    ssh root@201.79.10.142 "rm -f $remoteFileB64"
    $b64 = Get-Content $inputFile -Raw
    $b64 = $b64 -replace "`r", "" -replace "`n", ""
    $chunkSize = 1000
    for ($i = 0; $i -lt $b64.Length; $i += $chunkSize) {
        $chunk = $b64.Substring($i, [Math]::Min($chunkSize, $b64.Length - $i))
        ssh root@201.79.10.142 "echo -n '$chunk' >> $remoteFileB64"
        Write-Host "Sent chunk $i"
    }
}

Send-FileChunks "temp_b64.txt" "/tmp/settings.b64"
ssh root@201.79.10.142 "base64 -d /tmp/settings.b64 > /opt/nishan_backend/dashboard/templates/dashboard/settings.html"
Write-Host "settings.html done"

Send-FileChunks "temp_views_b64.txt" "/tmp/views.b64"
ssh root@201.79.10.142 "base64 -d /tmp/views.b64 > /opt/nishan_backend/dashboard/views.py"
Write-Host "views.py done"

ssh root@201.79.10.142 "systemctl restart nishan"
Write-Host "Restarted!"
