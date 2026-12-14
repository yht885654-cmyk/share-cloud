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

# 防止两次同步叠在一起
if (Test-Path $Lock) {
    $age = (Get-Date) - (Get-Item $Lock).LastWriteTime
    if ($age.TotalMinutes -lt 4) { exit 0 }
    Remove-Item $Lock -Force -ErrorAction SilentlyContinue
}
"$PID" | Set-Content -Path $Lock -Encoding UTF8

try {
    Set-Location $Repo

    # 1) 先拉远端（远端没有新东西时会很快返回）
    git fetch origin main 2>&1 | Out-Null
    $pullOut = git pull --rebase --autostash origin main 2>&1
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
        $pushOut = git push origin main 2>&1
        if ($LASTEXITCODE -eq 0) { Write-Log "[push] 已推送 $ahead 个提交" }
        else { Write-Log "[push] 失败（可能离线）：$($pushOut -join ' ')" }
    }
} finally {
    Remove-Item $Lock -Force -ErrorAction SilentlyContinue
}
