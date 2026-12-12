# ============================================================
#  AG-LIB: Antigravity 安装位置快速探测（供安装器/冻结/解冻共用）
# ============================================================
$ErrorActionPreference = 'Stop'

function Test-AgRoot([string]$Dir) {
    if (-not $Dir) { return $false }
    return (Test-Path -LiteralPath (Join-Path $Dir 'resources\app-update.yml')) -or
           (Test-Path -LiteralPath (Join-Path $Dir 'resources\app.asar'))
}

function Resolve-WorkingPython {
    param([string]$Preferred = '')
    $cands = New-Object System.Collections.Generic.List[string]
    if ($Preferred) { [void]$cands.Add($Preferred) }
    foreach ($d in @('python', 'py -3')) {
        if (-not $cands.Contains($d)) { [void]$cands.Add($d) }
    }
    foreach ($cand in $cands) {
        try {
            $exeOut = if ($cand -eq 'py -3') {
                (& py -3 -c "import sys; print(sys.executable)" 2>$null)
            } else {
                $cleanCand = $cand.Trim('"')
                (& $cleanCand -c "import sys; print(sys.executable)" 2>$null)
            }
            if ($LASTEXITCODE -eq 0 -and $exeOut) {
                $fullExe = ($exeOut | Select-Object -Last 1).ToString().Trim()
                if ($fullExe -and ($fullExe -notmatch 'WindowsApps\\python')) {
                    $hookCmd = if ($cand -eq 'python' -or $cand -eq 'py -3') {
                        $cand
                    } elseif ($fullExe.Contains(' ')) {
                        "`"$fullExe`""
                    } else {
                        $fullExe
                    }
                    return @{ cmd = $hookCmd; exe = $fullExe }
                }
            }
        } catch {}
    }
    return $null
}

function Find-AntigravityRoot {
    param([string]$AppDir = '')
    $found = $null

    # 1) 手动指定 / 环境变量覆盖
    if (-not $found -and $AppDir) {
        if (Test-AgRoot $AppDir) { $found = $AppDir }
    }
    if (-not $found -and $env:AGY_INSTALL_DIR) {
        if (Test-AgRoot $env:AGY_INSTALL_DIR) { $found = $env:AGY_INSTALL_DIR }
    }

    # 2) 运行中的 Antigravity 进程（指定 -Name，避免枚举全系统进程）
    if (-not $found) {
        $proc = Get-Process -Name 'Antigravity' -ErrorAction SilentlyContinue |
                Where-Object { $_.Path } | Select-Object -First 1
        if ($proc -and $proc.Path) {
            $d = Split-Path -Parent $proc.Path
            for ($i = 0; $i -lt 4 -and $d; $i++) {
                if (Test-AgRoot $d) { $found = $d; break }
                $d = Split-Path -Parent $d
            }
        }
    }

    # 3) 常见安装路径（O(1) 秒命中，避免先扫桌面大目录）
    if (-not $found) {
        $cands = @(
            (Join-Path $env:LOCALAPPDATA 'Programs\antigravity'),
            (Join-Path $env:LOCALAPPDATA 'Programs\Antigravity'),
            (Join-Path $env:LOCALAPPDATA 'Antigravity'),
            (Join-Path $env:PROGRAMFILES 'Antigravity'),
            (Join-Path ${env:ProgramFiles(x86)} 'Antigravity'),
            (Join-Path $env:PROGRAMFILES 'Google\Antigravity')
        )
        foreach ($c in $cands) {
            if (Test-AgRoot $c) { $found = $c; break }
        }
    }

    # 4) 注册表卸载信息
    if (-not $found) {
        $regPaths = @(
            'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
            'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
            'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
        )
        foreach ($rk in $regPaths) {
            $items = Get-ItemProperty $rk -ErrorAction SilentlyContinue |
                     Where-Object { $_.DisplayName -like '*Antigravity*' }
            foreach ($it in $items) {
                $cands = @($it.InstallLocation) + @($it.DisplayIcon)
                foreach ($c in $cands) {
                    if (-not $c) { continue }
                    if ($c -match '^"(.*)"$') { $c = $Matches[1] }
                    $c = ($c -split ',')[0]
                    if (Test-Path -LiteralPath $c) {
                        if ((Get-Item -LiteralPath $c).PSIsContainer) {
                            if (Test-AgRoot $c) { $found = $c; break }
                        } else {
                            $d = Split-Path -Parent $c
                            if (Test-AgRoot $d) { $found = $d; break }
                        }
                    }
                }
                if ($found) { break }
            }
            if ($found) { break }
        }
    }

    # 5) 桌面顶层（禁止 -Recurse）+ 开始菜单快捷方式
    if (-not $found) {
        $sh = $null
        try { $sh = New-Object -ComObject WScript.Shell } catch {}
        if ($sh) {
            $lnkList = New-Object System.Collections.Generic.List[object]
            $desk = Join-Path $env:USERPROFILE 'Desktop'
            if (Test-Path -LiteralPath $desk) {
                Get-ChildItem -LiteralPath $desk -File -Filter '*.lnk' -ErrorAction SilentlyContinue |
                    Where-Object { $_.Name -like '*antigravity*' } | ForEach-Object { [void]$lnkList.Add($_) }
            }
            foreach ($sm in @(
                (Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs'),
                (Join-Path $env:ProgramData 'Microsoft\Windows\Start Menu\Programs')
            )) {
                if (Test-Path -LiteralPath $sm) {
                    Get-ChildItem -LiteralPath $sm -Recurse -File -Filter '*.lnk' -ErrorAction SilentlyContinue |
                        Where-Object { $_.Name -like '*antigravity*' } | ForEach-Object { [void]$lnkList.Add($_) }
                }
            }
            foreach ($l in $lnkList) {
                try {
                    $tp = $sh.CreateShortcut($l.FullName).TargetPath
                    if ($tp -and (Test-Path -LiteralPath $tp)) {
                        $d = Split-Path -Parent $tp
                        for ($i = 0; $i -lt 4 -and $d; $i++) {
                            if (Test-AgRoot $d) { $found = $d; break }
                            $d = Split-Path -Parent $d
                        }
                    }
                } catch {}
                if ($found) { break }
            }
        }
    }

    # 6) 盘符浅扫（不递归子项目）
    if (-not $found) {
        foreach ($drive in (@('C:', 'D:', 'E:', 'F:', 'G:') | Where-Object { Test-Path -LiteralPath ($_ + '\') })) {
            foreach ($sub in @('Program Files', 'Program Files (x86)', 'Programs', 'Apps', 'Soft', 'Software', 'Antigravity')) {
                $p = Join-Path ($drive + '\') $sub
                if (-not (Test-Path -LiteralPath $p)) { continue }
                $hit = Get-ChildItem -LiteralPath $p -Directory -ErrorAction SilentlyContinue |
                       Where-Object { $_.Name -like '*antigravity*' } | Select-Object -First 1
                if ($hit -and (Test-AgRoot $hit.FullName)) { $found = $hit.FullName; break }
            }
            if ($found) { break }
        }
    }

    if ($found) {
        Write-Host ("  [i] Antigravity 安装位置: " + $found)
    }
    return $found
}
