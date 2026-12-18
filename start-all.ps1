# 启动 share-cloud 全部服务：
#   RabbitMQ  5672     → 1218 课 9.6 / 9.7 Spring Cloud Bus 的消息总线（本机 E:\RabbitMQ 便携版，未运行会自动拉起）
#   eureka-server 8761  → 注册中心（admin / 123456）
#   config-server 8001  → 1217 配置中心（native = 本地 classpath:/properties/；git = 远程仓库）
#                         + 1218 9.7 Bus 服务端：POST /actuator/busrefresh 一次广播刷新所有配置客户端
#   message-client 8081 → 生产服务（Eureka 客户端 + 配置客户端，@RefreshScope；提供 /message/send、/message/testconfig、/producerget）
#   user-client  8082 → 消费服务（Eureka 客户端 + 配置客户端，OpenFeign 调用 message-client，带 Resilience4j 熔断降级；/user/testconfig）
#   feign-demo   8080 → 1214 课 7.1 基础 Feign 演示（用 url 直连生产服务 http://localhost:8081/producerget）
# 用法：start-all.bat                 （默认 config-server 用 native 本地配置）
#       start-all.bat -ConfigProfile git   （config-server 改用远程 git 仓库的配置；1218 动态刷新演示用这个）
param(
    [ValidateSet("native", "git")]
    [string]$ConfigProfile = "native"
)
$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot

$logs = Join-Path $PSScriptRoot "logs"
if (-not (Test-Path $logs)) { New-Item -ItemType Directory -Path $logs | Out-Null }

# 0. 1218 课 9.6 / 9.7：Spring Cloud Bus 依赖 RabbitMQ（AMQP 5672），没起就自动拉起本机便携版
$rabitUp = Get-NetTCPConnection -LocalPort 5672 -State Listen -ErrorAction SilentlyContinue
if (-not $rabitUp) {
    $rabbitStart = "E:\RabbitMQ\start-rabbitmq.bat"
    if (Test-Path $rabbitStart) {
        Write-Host "[0/2] 启动 RabbitMQ（Spring Cloud Bus 消息总线）..."
        Start-Process -FilePath "cmd.exe" -ArgumentList "/c", "`"$rabbitStart`"" -WindowStyle Hidden | Out-Null
        for ($i = 1; $i -le 30; $i++) {
            Start-Sleep -Seconds 1
            if (Get-NetTCPConnection -LocalPort 5672 -State Listen -ErrorAction SilentlyContinue) { break }
        }
        if (Get-NetTCPConnection -LocalPort 5672 -State Listen -ErrorAction SilentlyContinue) { Write-Host "      RabbitMQ 已就绪：amqp://guest:guest@localhost:5672" }
        else { Write-Host "      RabbitMQ 30 秒内未就绪，Bus 可能不可用（检查 E:\RabbitMQ\data\log）" }
    } else {
        Write-Host "[0/2] 提示：本机未找到 E:\RabbitMQ\start-rabbitmq.bat，且 5672 未监听，Spring Cloud Bus 不可用"
    }
} else {
    Write-Host "[0/2] RabbitMQ 已在运行（5672）"
}

# Eureka console / API login (same as eureka-server application.yml spring.security.user)
$eurekaAuth = "Basic " + [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes("admin:123456"))
$eurekaHeaders = @{ Authorization = $eurekaAuth }

$apps = @(
    @{ Name = "eureka-server";  Jar = "eureka-server\target\eureka-server-1.0.0.jar";   Port = 8761; Health = "http://localhost:8761/" },
    @{ Name = "config-server";  Jar = "config-server\target\config-server-1.0.0.jar";   Port = 8001; Health = "http://localhost:8001/config-server/pro"; ExtraArgs = @("--spring.profiles.active=$ConfigProfile") },
    @{ Name = "message-client"; Jar = "message-client\target\message-client-1.0.0.jar"; Port = 8081; Health = "http://localhost:8081/message/send"; WaitEureka = @("CONFIG-SERVER") },
    @{ Name = "user-client";    Jar = "user-client\target\user-client-1.0.0.jar";       Port = 8082; Health = "http://localhost:8082/user/regist"; WaitEureka = @("CONFIG-SERVER", "MESSAGE-CLIENT") },
    @{ Name = "feign-demo";     Jar = "feign-demo\target\feign-demo-1.0.0.jar";         Port = 8080; Health = "http://localhost:8080/consumerget" }
)

# 1. 缺 jar 就打包
$missing = $apps | Where-Object { -not (Test-Path (Join-Path $PSScriptRoot $_.Jar)) }
if ($missing) {
    Write-Host "[1/2] 缺少 jar（" + (($missing | ForEach-Object { $_.Name }) -join ", ") + "），执行 mvn clean package ..."
    & mvn -B -q -DskipTests clean package
    if ($LASTEXITCODE -ne 0) { Write-Host "构建失败，请检查上面的 Maven 输出"; exit 1 }
}

# 2. 逐个启动并等待端口监听
Write-Host "[2/2] 启动服务 ..."
foreach ($app in $apps) {
    # 需要等某个依赖服务在 Eureka 注册完成后再启动当前服务（消费服务启动时要从注册表拿到生产服务）
    if ($app.WaitEureka) {
        foreach ($appName in $app.WaitEureka) {
            $registered = $false
            for ($i = 1; $i -le 60; $i++) {
                try {
                    $r = Invoke-WebRequest ("http://localhost:8761/eureka/apps/" + $appName) -Headers $eurekaHeaders -UseBasicParsing -TimeoutSec 3
                    # 必须等实例状态变成 UP 才算注册完成：刚注册时是 STARTING，配置客户端此时拉注册表会查不到 config-server
                    if ($r.StatusCode -eq 200 -and $r.Content -match '<status>UP</status>') { $registered = $true; break }
                } catch { }
                Start-Sleep -Seconds 1
            }
            if ($registered) { Write-Host ("      " + $appName + " 已在 Eureka 注册（UP），继续启动 " + $app.Name); Start-Sleep -Seconds 2 }
            else { Write-Host ("      等待 " + $appName + " 注册超时，继续启动 " + $app.Name) }
        }
    }

    $jar = Join-Path $PSScriptRoot $app.Jar
    if (-not (Test-Path $jar)) { Write-Host ("      跳过 " + $app.Name + "（jar 不存在）"); continue }
    $busy = Get-NetTCPConnection -LocalPort $app.Port -State Listen -ErrorAction SilentlyContinue
    if ($busy) { Write-Host ("      " + $app.Name + " 已在运行（端口 " + $app.Port + "）") }
    else {
        $out = Join-Path $logs ($app.Name + ".out.log")
        $err = Join-Path $logs ($app.Name + ".err.log")
        $argList = @("-jar", "`"$jar`"")
        if ($app.ExtraArgs) { $argList += $app.ExtraArgs }
        $proc = Start-Process -FilePath "java" -ArgumentList $argList -WorkingDirectory $PSScriptRoot -WindowStyle Hidden -PassThru -RedirectStandardOutput $out -RedirectStandardError $err
        Write-Host ("      " + $app.Name + " PID=" + $proc.Id + "，端口 " + $app.Port)

        $ok = $false
        for ($i = 1; $i -le 90; $i++) {
            Start-Sleep -Seconds 1
            if (Get-NetTCPConnection -LocalPort $app.Port -State Listen -ErrorAction SilentlyContinue) { $ok = $true; break }
        }
        if ($ok) { Write-Host ("      " + $app.Name + " 已就绪：" + $app.Health) }
        else { Write-Host ("      " + $app.Name + " 等待超时，请查看 logs\" + $app.Name + ".out.log") }
    }
}

Write-Host ""
Write-Host "注册中心：http://localhost:8761  （Eureka 控制台登录账号 admin / 123456）"
Write-Host "配置中心：http://localhost:8001/config-server/pro  （当前配置来源：" + $ConfigProfile + "）"
Write-Host "生产服务：http://localhost:8081/message/send"
Write-Host "消费服务（Feign + 熔断降级）：http://localhost:8082/user/regist"
Write-Host "配置读取验证：http://localhost:8082/user/testconfig   /   http://localhost:8081/message/testconfig"
Write-Host "基础 Feign 演示：http://localhost:8080/consumerget"
Write-Host ""
Write-Host "1218 动态刷新演示（config-server 需用 git 模式：start-all.bat -ConfigProfile git）："
Write-Host "  9.5 单客户端刷新：POST http://localhost:8082/actuator/refresh   → 只有 user-client 变成新值，message-client 仍是旧值"
Write-Host "  9.7 总线广播刷新：POST http://localhost:8001/actuator/busrefresh → 两个客户端同时变成新值（Bus 放在服务端，单一职责）"
Write-Host "  查看效果：http://localhost:8082/user/testconfig  与  http://localhost:8081/message/testconfig"
Write-Host ""
Write-Host "熔断降级演示：先确认 http://localhost:8082/user/regist 正常返回；"
Write-Host "再停掉生产服务（或访问后关闭 message-client）后连续访问 /user/regist，"
Write-Host "会看到 Feign 兜底 “Feign降级兜底==========...”，连续失败达到阈值后熔断器打开（OPEN），"
Write-Host "等待 10 秒后进入 HALF_OPEN 再自动尝试恢复。"
