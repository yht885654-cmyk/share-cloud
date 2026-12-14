# 启动 eureka-server（8761）与 feign-demo（8080）
# 说明：feign-demo 是第 4 项「用 Feign 实现服务调用」的演示模块，
#       它调用的是生产服务（组员负责，默认地址 http://localhost:8081/producerget）。
#       生产服务未启动时，本脚本只保证 feign-demo 的 8080 端口在监听。
$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot

$logs = Join-Path $PSScriptRoot "logs"
if (-not (Test-Path $logs)) { New-Item -ItemType Directory -Path $logs | Out-Null }

$apps = @(
    @{ Name = "eureka-server"; Jar = "eureka-server\target\eureka-server-1.0.0.jar"; Port = 8761; Health = "http://localhost:8761/" },
    @{ Name = "feign-demo";    Jar = "feign-demo\target\feign-demo-1.0.0.jar";       Port = 8080; Health = "http://localhost:8080/consumerget" }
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
    $jar = Join-Path $PSScriptRoot $app.Jar
    if (-not (Test-Path $jar)) { Write-Host ("      跳过 " + $app.Name + "（jar 不存在）"); continue }
    $busy = Get-NetTCPConnection -LocalPort $app.Port -State Listen -ErrorAction SilentlyContinue
    if ($busy) { Write-Host ("      " + $app.Name + " 已在运行（端口 " + $app.Port + "）"); continue }

    $out = Join-Path $logs ($app.Name + ".out.log")
    $err = Join-Path $logs ($app.Name + ".err.log")
    $proc = Start-Process -FilePath "java" -ArgumentList "-jar", "`"$jar`"" -WorkingDirectory $PSScriptRoot -WindowStyle Hidden -PassThru -RedirectStandardOutput $out -RedirectStandardError $err
    Write-Host ("      " + $app.Name + " PID=" + $proc.Id + "，端口 " + $app.Port)

    $ok = $false
    for ($i = 1; $i -le 90; $i++) {
        Start-Sleep -Seconds 1
        if (Get-NetTCPConnection -LocalPort $app.Port -State Listen -ErrorAction SilentlyContinue) { $ok = $true; break }
    }
    if ($ok) { Write-Host ("      " + $app.Name + " 已就绪：" + $app.Health) }
    else { Write-Host ("      " + $app.Name + " 等待超时，请查看 logs\" + $app.Name + ".out.log") }
}

Write-Host ""
Write-Host "注册中心：http://localhost:8761"
Write-Host "Feign 演示：http://localhost:8080/consumerget（默认调用组员的生产服务 http://localhost:8081/producerget）"
