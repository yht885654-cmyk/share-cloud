# 启动注册中心 eureka-server（8761）
$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot

$jar  = Join-Path $PSScriptRoot "eureka-server\target\eureka-server-1.0.0.jar"
$logs = Join-Path $PSScriptRoot "logs"
if (-not (Test-Path $logs)) { New-Item -ItemType Directory -Path $logs | Out-Null }

if (-not (Test-Path $jar)) {
    Write-Host "[1/2] 未找到 jar，开始执行 mvn clean package ..."
    & mvn -B -q -DskipTests clean package
    if ($LASTEXITCODE -ne 0) { Write-Host "构建失败，请检查上面的 Maven 输出"; exit 1 }
}
Write-Host "[2/2] 启动 eureka-server ..."
$out = Join-Path $logs "eureka-server.out.log"
$err = Join-Path $logs "eureka-server.err.log"
$proc = Start-Process -FilePath "java" -ArgumentList "-jar", "`"$jar`"" -WorkingDirectory $PSScriptRoot -WindowStyle Hidden -PassThru -RedirectStandardOutput $out -RedirectStandardError $err
Write-Host ("      PID = " + $proc.Id + "，日志 logs\eureka-server.out.log")

$ok = $false
for ($i = 1; $i -le 60; $i++) {
    Start-Sleep -Seconds 1
    try {
        $resp = Invoke-WebRequest -Uri "http://localhost:8761/" -UseBasicParsing -TimeoutSec 2
        if ($resp.StatusCode -eq 200) { $ok = $true; break }
    } catch { }
}
if ($ok) {
    Write-Host ""
    Write-Host "注册中心已就绪：http://localhost:8761"
} else {
    Write-Host "等待超时，请查看 logs\eureka-server.out.log"
    exit 1
}
