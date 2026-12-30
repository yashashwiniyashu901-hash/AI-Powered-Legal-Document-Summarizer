Write-Host "Starting LegalBrief AI..." -ForegroundColor Cyan

# Kill any existing processes on our ports
Get-NetTCPConnection -LocalPort 4000 -ErrorAction SilentlyContinue | Select-Object -ExpandProperty OwningProcess -Unique | ForEach-Object { Stop-Process -Id $_ -Force -ErrorAction SilentlyContinue }
Get-NetTCPConnection -LocalPort 5173 -ErrorAction SilentlyContinue | Select-Object -ExpandProperty OwningProcess -Unique | ForEach-Object { Stop-Process -Id $_ -Force -ErrorAction SilentlyContinue }
Start-Sleep -Seconds 2

Write-Host "Starting backend..." -ForegroundColor Yellow
Start-Process powershell -ArgumentList "-NoExit", "-Command", "cd 'C:\Users\yasha\OneDrive\Desktop\Major project\backend'; npm run dev" -WindowStyle Normal

# Wait for backend to be ready
$maxWait = 30
$ready = $false
for ($i = 0; $i -lt $maxWait; $i++) {
    Start-Sleep -Seconds 1
    try {
        $tcp = New-Object System.Net.Sockets.TcpClient
        $tcp.Connect("127.0.0.1", 4000)
        $tcp.Close()
        $ready = $true
        break
    } catch {}
}

if ($ready) {
    Write-Host "Backend ready on :4000" -ForegroundColor Green
    Write-Host "Starting frontend..." -ForegroundColor Yellow
    Start-Process powershell -ArgumentList "-NoExit", "-Command", "cd 'C:\Users\yasha\OneDrive\Desktop\Major project\frontend'; npm run dev" -WindowStyle Normal
    Write-Host "Both servers running!" -ForegroundColor Green
    Write-Host "  Backend:  http://localhost:4000" -ForegroundColor Cyan
    Write-Host "  Frontend: http://localhost:5173" -ForegroundColor Cyan
} else {
    Write-Host "Backend failed to start on port 4000" -ForegroundColor Red
}
