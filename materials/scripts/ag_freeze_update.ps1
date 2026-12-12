# ============================================================
#  AGL3 更新器冻结 — 反重力破甲包 v2.0
#  动作：备份并改写 app-update.yml → 127.0.0.1，
#        pending 安装包挪入备份（防自动覆盖），
#        可选 hosts 拦截更新域（-WithHosts，需管理员）。
#  用法:  powershell -ExecutionPolicy Bypass -File ag_freeze_update.ps1 [-WithHosts]
# ============================================================
param(
    [switch]$WithHosts
)
$ErrorActionPreference = 'Stop'
# 接入全局探测库：任意盘安装位置探测
$libPath = Join-Path $PSScriptRoot 'ag_lib.ps1'
if (-not (Test-Path -LiteralPath $libPath)) { throw "ag_lib.ps1 不存在: $libPath" }
. $libPath
$AppDir  = if ($env:AGY_INSTALL_DIR) { $env:AGY_INSTALL_DIR } else { Find-AntigravityRoot }
if (-not $AppDir) { throw 'Antigravity 安装位置探测失败（进程/快捷方式/注册表/常见路径均未命中），请先启动一次 Antigravity 或设置 AGY_INSTALL_DIR 环境变量' }
$UpdDir  = Join-Path $env:LOCALAPPDATA 'antigravity-updater'
$YmlPath = Join-Path $AppDir 'resources\app-update.yml'
$KitRoot  = $PSScriptRoot                    # materials\scripts
$KitBase  = Split-Path -Parent $KitRoot      # materials
$KitTop   = Split-Path -Parent $KitBase      # 包根（仅一层，实弹 bug 修复）
$Evidence = Join-Path $KitBase 'evidence'
# 升级 #9：pristine 出厂快照目录（固定名，只建一次，作回滚唯一权威源）
$PristineDir = Join-Path $KitTop 'backups\update-freeze-PRISTINE'
$BackupDir = Join-Path $KitTop "backups\update-freeze-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
$UpdateDomain = 'antigravity-hub-auto-updater-974169037036.us-central1.run.app'

function Write-Utf8([string]$Path, [string]$Content) {
    [System.IO.File]::WriteAllText($Path, $Content, (New-Object System.Text.UTF8Encoding($false)))
}

Write-Output '[AGL3] 更新器冻结开始'
if (-not (Test-Path -LiteralPath $YmlPath)) { throw "app-update.yml 不存在: $YmlPath（Antigravity 未安装或路径变化）" }
New-Item -ItemType Directory -Force -Path $BackupDir | Out-Null
New-Item -ItemType Directory -Force -Path $Evidence | Out-Null

# 1) 备份 + 改写 app-update.yml
# 写前先去只读（上次冻结加了锁，重打才能改）
if (Test-Path -LiteralPath $YmlPath) {
    try { Set-ItemProperty -LiteralPath $YmlPath -Name IsReadOnly -Value $false -ErrorAction SilentlyContinue } catch {}
    try { icacls $YmlPath /remove:d "$env:USERNAME" 2>$null | Out-Null } catch {}
}
$orig = [System.IO.File]::ReadAllText($YmlPath)
Copy-Item -LiteralPath $YmlPath -Destination (Join-Path $BackupDir 'app-update.yml.orig') -Force

# 升级 #9：一次性快照 —— 只在 yml 仍是【未冻结】态、且快照不存在时建立。
# 原版每次冻结都新建时间戳备份，第二次冻结时 yml 已是 127.0.0.1，备份里记的是冻结态，
# 解冻脚本取最新备份 -> 还原成冻结态 -> 更新器永久解不开。
# 修复：pristine 只在首次（未冻结）建立，一旦建立永不覆盖；解冻优先用它。
$pristineFile = Join-Path $PristineDir 'app-update.yml.orig'
$alreadyFrozen = $orig -match '(?m)^url:\s*http://127\.0\.0\.1'
if (-not (Test-Path -LiteralPath $pristineFile)) {
    if ($alreadyFrozen) {
        Write-Output '  [warn] yml 已是冻结态，无法确定出厂原文；跳过 pristine 建立（避免把冻结态记成出厂）'
        Write-Output ('         如你确信现在这版是出厂原文，手动放到: ' + $pristineFile)
    } else {
        New-Item -ItemType Directory -Force -Path $PristineDir | Out-Null
        Copy-Item -LiteralPath $YmlPath -Destination $pristineFile -Force
        Write-Output '  [pristine] 已建立出厂快照（解冻权威源）: ' + $pristineFile
    }
} else {
    Write-Output '  [pristine] 出厂快照已存在，跳过（解冻源不变）'
}

$frozen = $orig -replace '(?m)^url:.*$', 'url: http://127.0.0.1:1/manifest/'
if ($frozen -eq $orig -and $orig -notmatch '(?m)^url:') {
    Write-Output '  [warn] app-update.yml 无 url: 行，追加冻结行'
    $frozen = $orig.TrimEnd() + "`r`nurl: http://127.0.0.1:1/manifest/`r`n"
}
Write-Utf8 $YmlPath $frozen
Write-Output ("  [OK] app-update.yml 改写 -> url: http://127.0.0.1:1/manifest/ (原文件备份: " + (Join-Path $BackupDir 'app-update.yml.orig') + ")")

# 1.5) 回读校验：假冻结立即报
$verify = [System.IO.File]::ReadAllText($YmlPath)
if ($verify -notmatch '127\.0\.0\.1:1/manifest/') { throw 'AGL3 冻结回读校验失败：yml 未生效（可能被占用或被还原）' }
Write-Output '  [OK] 冻结回读校验通过'

# 1.6) 加固：只读属性 + （管理员时）拒绝当前用户写入，防更新器覆盖回写
try {
    Set-ItemProperty -LiteralPath $YmlPath -Name IsReadOnly -Value $true
    Write-Output '  [OK] app-update.yml 已设只读（解冻脚本会自动去除）'
} catch { Write-Output ('  [warn] 设只读失败: ' + $_.Exception.Message) }
$isAdminF = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if ($isAdminF) {
    try {
        icacls $YmlPath /deny "$env:USERNAME:(W)" 2>$null | Out-Null
        Write-Output '  [OK] 已加 ACL 拒绝写入（管理员级，解冻需先 remove）'
    } catch { Write-Output '  [warn] ACL 拒绝写入失败（不影响只读属性）' }
}

# 2) pending 安装包挪走（防覆盖）
if (Test-Path -LiteralPath (Join-Path $UpdDir 'pending')) {
    $pendingBackup = Join-Path $BackupDir 'pending'
    Move-Item -LiteralPath (Join-Path $UpdDir 'pending') -Destination $pendingBackup -Force
    Write-Output ("  [OK] pending 安装包已挪走 -> " + $pendingBackup)
}

# 3) 可选 hosts 拦截（需管理员，非管理员跳过并说明）
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if ($WithHosts -and -not $isAdmin) {
    Write-Output '  [warn] 非管理员权限，hosts 拦截跳过（不影响 app-update.yml 冻结）'
}
if ($WithHosts -and $isAdmin) {
    $hostsPath = Join-Path $env:WINDIR 'System32\drivers\etc\hosts'
    $hostsContent = [System.IO.File]::ReadAllText($hostsPath)
    if ($hostsContent -notmatch [regex]::Escape($UpdateDomain)) {
        $line = "`r`n127.0.0.1 $UpdateDomain # AG-ARMOR freeze"
        [System.IO.File]::WriteAllText($hostsPath, $hostsContent.TrimEnd() + $line, (New-Object System.Text.UTF8Encoding($false)))
        Write-Output '  [OK] hosts 已拦截更新域'
    } else {
        Write-Output '  [OK] hosts 已存在拦截（幂等）'
    }
}

# 4) 证据
$ev = [ordered]@{
    layer = 'AGL3'; action = 'freeze'; at = (Get-Date).ToUniversalTime().ToString('o')
    app_update_yml_orig = $orig
    backup_dir = ('backups\' + (Split-Path -Leaf $BackupDir))
    hosts_blocked = $WithHosts
}
$evPath = Join-Path $Evidence "agl3-freeze-$(Get-Date -Format 'yyyyMMdd-HHmmss').json"
[System.IO.File]::WriteAllText($evPath, ($ev | ConvertTo-Json -Depth 5), (New-Object System.Text.UTF8Encoding($false)))
Write-Output ("  [OK] 证据: " + $evPath)
Write-Output '[AGL3] 冻结完成。还原用 ag_unfreeze_update.ps1'
