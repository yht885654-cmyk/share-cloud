# 停止 eureka-server（8761）与 feign-demo（8080）
$patterns = @("*eureka-server*", "*feign-demo*")
$targets = Get-CimInstance Win32_Process -Filter "Name = 'java.exe'" |
    Where-Object { $cmd = $_.CommandLine; $patterns | Where-Object { $cmd -like $_ } }
if ($targets) {
    foreach ($p in $targets) {
        Write-Host ("停止 PID " + $p.ProcessId)
        Stop-Process -Id $p.ProcessId -Force -ErrorAction SilentlyContinue
    }
    Start-Sleep -Seconds 2
    Write-Host "已停止。"
} else {
    Write-Host "没有正在运行的 eureka-server / feign-demo。"
}
