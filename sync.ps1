# share-cloud 三方同步脚本（本地 E 盘 <-> GitHub）
# 由计划任务每 5 分钟调用一次；也可以手动双击 sync.bat 运行。
# 逻辑：先拉取远端（变基方式，避免合并提交），再把本地改动提交并推送。

$ErrorActionPreference = "Continue"
$Repo = "E:\deepseek\share-cloud"
$LogDir = Join-Path $Repo "logs"
$Log = Join-Path $LogDir "sync.log"
$Lock = Join-Path $LogDir "sync.lock"

if (-not (Test-Path $LogDir)) { New-Item -ItemType Directory -Path $LogDir -Force | Out-Null }

function Write-Log([string]$msg) {
    $line = "[{0}] {1}" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss"), $msg
    Add-Content -Path $Log -Value $line -Encoding UTF8
}

# 防止两次同步叠在一起；如果锁还在但对应进程已经不在（例如网络卡住被任务超时终止），清掉它继续跑
if (Test-Path $Lock) {
    $lockPid = 0
    try { $lockPid = [int]((Get-Content $Lock -ErrorAction Stop | Select-Object -First 1).Trim()) } catch { $lockPid = 0 }
    $alive = $false
    if ($lockPid -gt 0) { $alive = [bool](Get-Process -Id $lockPid -ErrorAction SilentlyContinue) }
    if ($alive) { exit 0 }
    Remove-Item $Lock -Force -ErrorAction SilentlyContinue
}
"$PID" | Set-Content -Path $Lock -Encoding UTF8

# 0) 网络方式：全局 git 配了本机代理、但代理没开时，本轮改用直连（git 命令临时不写代理参数），
#    这样即使代理软件没启动，本地改动也能照常同步到 GitHub
$proxy = (git config --global --get http.proxy) 2>$null
$gitNet = @()
if ($proxy -match '127\.0\.0\.1:7890') {
    $tcp = New-Object System.Net.Sockets.TcpClient
    try { $ok = $tcp.ConnectAsync('127.0.0.1', 7890).Wait(600) } catch { $ok = $false }
    $tcp.Close()
    if (-not $ok) {
        $gitNet = @('-c', 'http.proxy=', '-c', 'https.proxy=')
    }
}
# 网络慢/被重置时 git 不要一直挂着：15 秒没有数据就失败返回（否则任务超过 3 分钟会被结束、留下锁文件）
$gitNet += @('-c', 'http.lowSpeedLimit=1000', '-c', 'http.lowSpeedTime=15')

try {
    Set-Location $Repo

    # 1) 先拉远端（远端没有新东西时会很快返回）
    & git @gitNet fetch origin main 2>&1 | Out-Null
    $pullOut = & git @gitNet pull --rebase --autostash origin main 2>&1
    if ($LASTEXITCODE -ne 0) {
        Write-Log "[pull] 失败（可能离线）：$($pullOut -join ' ')"
    }

    # 2) 本地有改动就提交
    $status = git status --porcelain
    if ($status) {
        git add -A 2>&1 | Out-Null
        $msg = "sync: 自动同步 " + (Get-Date -Format "yyyy-MM-dd HH:mm")
        git commit -m $msg 2>&1 | Out-Null
        Write-Log "[commit] 已提交本地改动：$($status -split "`n" | Measure-Object | Select-Object -ExpandProperty Count) 个文件"
    }

    # 3) 本地比远端多提交就推送
    $ahead = git rev-list --count origin/main..HEAD
    if ([int]$ahead -gt 0) {
        $pushOut = & git @gitNet push origin main 2>&1
        if ($LASTEXITCODE -eq 0) { Write-Log "[push] 已推送 $ahead 个提交" }
        else { Write-Log "[push] 失败（可能离线）：$($pushOut -join ' ')" }
    }
} finally {
    Remove-Item $Lock -Force -ErrorAction SilentlyContinue
}
