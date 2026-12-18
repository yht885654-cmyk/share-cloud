# 停止 share-cloud 的全部服务：eureka-server（8761）、config-server（8001）、message-client（8081）、user-client（8082）、feign-demo（8080）
# 只结束命令行里带这些模块 jar 名的 java 进程，不会误伤其他 Java 程序。
$patterns = @("*eureka-server*1.0.0.jar*", "*config-server*1.0.0.jar*", "*message-client*1.0.0.jar*", "*user-client*1.0.0.jar*", "*feign-demo*1.0.0.jar*")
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
    Write-Host "没有正在运行的 eureka-server / config-server / message-client / user-client / feign-demo。"
}
