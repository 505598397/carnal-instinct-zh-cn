param(
    [Parameter(Position = 0)]
    [string]$GameDir = '',
    [string]$OutDir = '',
    [string]$SavedDir = '',
    [string]$Note = '',
    [switch]$NonInteractive
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$PkgRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$SumsPath = Join-Path $PkgRoot 'SHA256SUMS'
$ExpectedRelExe = 'Carnal_Instinct_UE5\Binaries\Win64\Carnal_Instinct_UE5-Win64-Shipping.exe'
$ExpectedExeSha256 = '2727c215a91867e0ae150b5d35cb42ca49293d6cc3183ac347572b67cf0e6949'
$ReceiptName = '.ci-zh-installed.json'
$MaxHashBytes = 50 * 1024 * 1024
$MaxTextBytes = 2 * 1024 * 1024
$BaseChunkPattern = '^(global\.(ucas|utoc)|pakchunk(0|100[1-9]|101[0-4])-Windows\.(pak|utoc|ucas))$'
$PatchPattern = '^pakchunk\d+-Independent.*_P\.(pak|utoc|ucas)$'

function Read-ExpectedHashes([string]$Path) {
    $map = @{}
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        return $map
    }
    foreach ($rawLine in (Get-Content -LiteralPath $Path -Encoding UTF8)) {
        $line = $rawLine.Trim()
        if ([string]::IsNullOrWhiteSpace($line)) { continue }
        if ($line -match '^([0-9a-fA-F]{64})\s+\*?(patch/Carnal_Instinct_UE5/Content/Paks/[^\\/]+)$') {
            $hash = $matches[1].ToLowerInvariant()
            $name = Split-Path -Leaf ($matches[2].Replace('/', '\'))
            if ($name -match $PatchPattern) {
                $map[$name] = $hash
            }
        }
    }
    return $map
}

function Protect-Privacy([string]$Text) {
    if ([string]::IsNullOrEmpty($Text)) { return '' }
    $out = $Text
    if ($env:USERPROFILE -and $env:USERPROFILE.Length -ge 4) {
        $out = [regex]::Replace($out, [regex]::Escape($env:USERPROFILE), '<USER_PROFILE>', [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
    }
    $out = [regex]::Replace($out, '(?i)[A-Z]:[\\/]U[s]ers[\\/][^\\/:*?"<>|\r\n]+', '<USER_PROFILE>')
    if ($env:USERNAME -and $env:USERNAME.Length -ge 3) {
        $out = [regex]::Replace($out, '(?<![A-Za-z0-9_])' + [regex]::Escape($env:USERNAME) + '(?![A-Za-z0-9_])', '<USER>', [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
    }
    if ($env:COMPUTERNAME -and $env:COMPUTERNAME.Length -ge 3) {
        $out = [regex]::Replace($out, '(?<![A-Za-z0-9_])' + [regex]::Escape($env:COMPUTERNAME) + '(?![A-Za-z0-9_])', '<HOST>', [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
    }
    return $out
}

function Read-TailUtf8([string]$FilePath, [int]$MaxBytes) {
    $fi = Get-Item -LiteralPath $FilePath -ErrorAction Stop
    $fs = [System.IO.File]::Open($FilePath, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
    try {
        $truncated = $false
        if ($fi.Length -gt $MaxBytes) {
            [void]$fs.Seek(-$MaxBytes, [System.IO.SeekOrigin]::End)
            $truncated = $true
        }
        $toRead = [int]($fs.Length - $fs.Position)
        $buf = New-Object byte[] $toRead
        $read = 0
        while ($read -lt $toRead) {
            $n = $fs.Read($buf, $read, $toRead - $read)
            if ($n -le 0) { break }
            $read += $n
        }
        $text = [System.Text.Encoding]::UTF8.GetString($buf, 0, $read)
        if ($truncated) {
            $text = "[... truncated to last $MaxBytes bytes of $($fi.Length) total ...]`r`n" + $text
        }
        return (Protect-Privacy $text)
    } finally {
        $fs.Dispose()
    }
}

function Test-CiGameRoot([string]$Candidate) {
    if ([string]::IsNullOrWhiteSpace($Candidate)) { return $false }
    $cleaned = $Candidate.Trim().Trim('"')
    return (Test-Path -LiteralPath (Join-Path $cleaned $ExpectedRelExe) -PathType Leaf)
}

function Find-CiGameRoot {
    $candidates = New-Object System.Collections.Generic.List[string]
    $candidates.Add($PkgRoot)
    $p = Split-Path -Parent $PkgRoot
    if ($p) {
        $candidates.Add($p)
        $candidates.Add((Join-Path $p 'CarnalInstinct'))
        $gp = Split-Path -Parent $p
        if ($gp) {
            $candidates.Add($gp)
            $candidates.Add((Join-Path $gp 'CarnalInstinct'))
        }
    }
    foreach ($drive in Get-PSDrive -PSProvider FileSystem -ErrorAction SilentlyContinue) {
        foreach ($sub in @(
            'CarnalInstinct',
            'Games\CarnalInstinct',
            'SteamLibrary\steamapps\common\Carnal Instinct',
            'Program Files (x86)\Steam\steamapps\common\Carnal Instinct',
            'Program Files\Steam\steamapps\common\Carnal Instinct'
        )) {
            $candidates.Add((Join-Path $drive.Root $sub))
        }
    }
    foreach ($c in $candidates) {
        if (Test-CiGameRoot $c) { return (Resolve-Path -LiteralPath $c).Path }
    }
    return $null
}

function Pick-FolderDialog([string]$Description) {
    Add-Type -AssemblyName System.Windows.Forms
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
    $dlg.Description = $Description
    $dlg.ShowNewFolderButton = $false
    if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
        return $dlg.SelectedPath
    }
    return $null
}

$ExpectedHashes = Read-ExpectedHashes $SumsPath

$PkgVersion = 'independent-zh-cn'
$ManifestPath = Join-Path $PkgRoot 'manifest.json'
if (Test-Path -LiteralPath $ManifestPath -PathType Leaf) {
    try {
        $mf = Get-Content -LiteralPath $ManifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($mf.version) { $PkgVersion = "v$($mf.version)" }
    } catch {}
}

Write-Host '============================================================'
Write-Host '  Carnal Instinct 汉化诊断日志 一键导出工具 (只读/自动脱敏)'
Write-Host "  对应版本  ：$PkgVersion"
Write-Host '  隐私保护  ：不导出 .sav 存档、.dmp 转储或截图，自动脱敏用户名'
Write-Host '============================================================'
Write-Host ''

$ResolvedGame = $null
if ($GameDir) {
    $cleaned = $GameDir.Trim().Trim('"')
    if (Test-CiGameRoot $cleaned) {
        $ResolvedGame = (Resolve-Path -LiteralPath $cleaned).Path
    } elseif (Test-Path -LiteralPath (Join-Path $cleaned 'Carnal_Instinct_UE5-Win64-Shipping.exe') -PathType Leaf) {
        $back = Resolve-Path -LiteralPath (Join-Path $cleaned '..\..\..') -ErrorAction SilentlyContinue
        if ($back -and (Test-CiGameRoot $back.Path)) { $ResolvedGame = $back.Path }
    }
} else {
    $AutoFound = Find-CiGameRoot
    if ($AutoFound) {
        Write-Host "已自动检测到游戏目录：$AutoFound"
        $ResolvedGame = $AutoFound
    } elseif (-not $NonInteractive) {
        Write-Host '未自动检测到游戏目录，请在弹窗中选择游戏根目录（也可取消仅导出系统/日志信息）...'
        $Picked = Pick-FolderDialog '请选择包含 Carnal_Instinct_UE5 文件夹的游戏根目录'
        if ($Picked -and (Test-CiGameRoot $Picked)) { $ResolvedGame = (Resolve-Path -LiteralPath $Picked).Path }
    }
}

$PlayerNote = $Note
if (-not $NonInteractive -and [string]::IsNullOrWhiteSpace($PlayerNote)) {
    Write-Host ''
    $PlayerNote = Read-Host '请简短描述遇到的问题（如“左键无法攻击”，直接按 Enter 跳过）'
}

$TargetOutDir = $OutDir
if ([string]::IsNullOrWhiteSpace($TargetOutDir)) {
    $TargetOutDir = $PkgRoot
}
try {
    if (-not (Test-Path -LiteralPath $TargetOutDir -PathType Container)) {
        New-Item -ItemType Directory -Path $TargetOutDir -Force | Out-Null
    }
    $probe = Join-Path $TargetOutDir ('.diag-write-test-' + [guid]::NewGuid().ToString('N'))
    [System.IO.File]::WriteAllText($probe, 'ok')
    Remove-Item -LiteralPath $probe -Force
} catch {
    $TargetOutDir = [Environment]::GetFolderPath('Desktop')
}

$Stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$ZipPath = Join-Path $TargetOutDir "CarnalInstinct-Diag-$Stamp.zip"
$StageRoot = Join-Path $env:TEMP ('ci-diag-' + [guid]::NewGuid().ToString('N').Substring(0, 10))
New-Item -ItemType Directory -Path $StageRoot -Force | Out-Null

try {
    $NowLocal = Get-Date
    $NowUtc = $NowLocal.ToUniversalTime()

    # 1. System & hardware summary
    $sysInfo = [ordered]@{
        os_caption = 'unknown'
        os_version = [Environment]::OSVersion.VersionString
        cpu = 'unknown'
        ram_gb = $null
        gpus = @()
        culture = (Get-Culture).Name
        ui_culture = (Get-UICulture).Name
        powershell_version = $PSVersionTable.PSVersion.ToString()
    }
    try {
        $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop
        $sysInfo.os_caption = $os.Caption
        $sysInfo.os_version = "$($os.Version) (Build $($os.BuildNumber))"
    } catch {}
    try {
        $cpu = Get-CimInstance -ClassName Win32_Processor -ErrorAction Stop | Select-Object -First 1
        if ($cpu) { $sysInfo.cpu = $cpu.Name.Trim() }
    } catch {}
    try {
        $cs = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction Stop
        if ($cs) { $sysInfo.ram_gb = [math]::Round($cs.TotalPhysicalMemory / 1GB, 2) }
    } catch {}
    try {
        $gpus = @(Get-CimInstance -ClassName Win32_VideoController -ErrorAction Stop | ForEach-Object {
            [ordered]@{ name = $_.Name; driver_version = $_.DriverVersion }
        })
        $sysInfo.gpus = $gpus
    } catch {}

    # 2. Executable info
    $exeInfo = [ordered]@{
        found = $false
        file_version = $null
        product_version = $null
        bytes = $null
        sha256 = $null
        baseline_sha256 = $ExpectedExeSha256
        match_status = 'GAME_DIR_NOT_FOUND'
    }
    if ($ResolvedGame) {
        $exePath = Join-Path $ResolvedGame $ExpectedRelExe
        if (Test-Path -LiteralPath $exePath -PathType Leaf) {
            $exeItem = Get-Item -LiteralPath $exePath
            $exeSha = (Get-FileHash -LiteralPath $exePath -Algorithm SHA256).Hash.ToLowerInvariant()
            $exeInfo.found = $true
            $exeInfo.file_version = $exeItem.VersionInfo.FileVersion
            $exeInfo.product_version = $exeItem.VersionInfo.ProductVersion
            $exeInfo.bytes = $exeItem.Length
            $exeInfo.sha256 = $exeSha
            $exeInfo.match_status = if ($exeSha -eq $ExpectedExeSha256) { 'MATCH' } else { 'MISMATCH' }
        }
    }

    # 3. Paks inventory & patch check
    $paksInventory = @()
    $patchCheck = @()
    $extraMods = @()
    $installedPatchFiles = @{}
    $receiptIncluded = $false

    if ($ResolvedGame) {
        $paksDir = Join-Path $ResolvedGame 'Carnal_Instinct_UE5\Content\Paks'
        if (Test-Path -LiteralPath $paksDir -PathType Container) {
            $allPakFiles = Get-ChildItem -LiteralPath $paksDir -Recurse -File -ErrorAction SilentlyContinue | Sort-Object FullName
            foreach ($f in $allPakFiles) {
                $rel = $f.FullName.Substring($paksDir.Length).TrimStart('\', '/').Replace('\', '/')
                $sha = $null
                if ($f.Length -le $MaxHashBytes) {
                    try { $sha = (Get-FileHash -LiteralPath $f.FullName -Algorithm SHA256).Hash.ToLowerInvariant() } catch {}
                }
                $paksInventory += [ordered]@{
                    name = $f.Name
                    rel_path = $rel
                    bytes = $f.Length
                    last_write_utc = $f.LastWriteTimeUtc.ToString('o')
                    sha256 = $sha
                }
                if ($f.Name -match $PatchPattern) {
                    $installedPatchFiles[$f.Name] = $sha
                } elseif ($f.Name -match '\.(pak|utoc|ucas)$' -and $f.Name -notmatch $BaseChunkPattern) {
                    $extraMods += [ordered]@{ name = $f.Name; rel_path = $rel; bytes = $f.Length; sha256 = $sha; status = 'EXTRA_OR_CONFLICTING_MOD' }
                }
            }

            foreach ($expName in ($ExpectedHashes.Keys | Sort-Object)) {
                $expSha = $ExpectedHashes[$expName]
                if ($installedPatchFiles.ContainsKey($expName)) {
                    $actSha = $installedPatchFiles[$expName]
                    $st = if ($actSha -eq $expSha) { 'OK' } else { 'HASH_MISMATCH' }
                    $patchCheck += [ordered]@{ name = $expName; status = $st; expected_sha256 = $expSha; actual_sha256 = $actSha }
                } else {
                    $patchCheck += [ordered]@{ name = $expName; status = 'MISSING'; expected_sha256 = $expSha; actual_sha256 = $null }
                }
            }

            $receiptPath = Join-Path $paksDir $ReceiptName
            if (Test-Path -LiteralPath $receiptPath -PathType Leaf) {
                $recText = Read-TailUtf8 $receiptPath $MaxTextBytes
                [System.IO.File]::WriteAllText((Join-Path $StageRoot 'installed_receipt.json'), $recText, (New-Object System.Text.UTF8Encoding($false)))
                $receiptIncluded = $true
            }
        }
    }

    # 4. Saved\ inventory & privacy-safe text logs/configs/crash contexts
    $ResolvedSaved = if ($SavedDir) { $SavedDir.Trim().Trim('"') } else { Join-Path $env:LOCALAPPDATA 'Carnal_Instinct_UE5\Saved' }
    $saveInventory = @()
    $copiedLogs = @()
    $copiedConfigs = @()
    $copiedCrashTexts = @()
    $skippedDmps = @()

    if (Test-Path -LiteralPath $ResolvedSaved -PathType Container) {
        $sgDir = Join-Path $ResolvedSaved 'SaveGames'
        if (Test-Path -LiteralPath $sgDir -PathType Container) {
            foreach ($sf in (Get-ChildItem -LiteralPath $sgDir -Recurse -File -ErrorAction SilentlyContinue | Sort-Object Name)) {
                $rel = $sf.FullName.Substring($sgDir.Length).TrimStart('\', '/').Replace('\', '/')
                $saveInventory += [ordered]@{ rel_path = $rel; bytes = $sf.Length; last_write_utc = $sf.LastWriteTimeUtc.ToString('o') }
            }
        }

        $logsDir = Join-Path $ResolvedSaved 'Logs'
        if (Test-Path -LiteralPath $logsDir -PathType Container) {
            $dstLogs = Join-Path $StageRoot 'logs'
            $logFiles = Get-ChildItem -LiteralPath $logsDir -Filter '*.log' -File -ErrorAction SilentlyContinue |
                Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 5
            foreach ($lf in $logFiles) {
                try {
                    if (-not (Test-Path -LiteralPath $dstLogs)) { New-Item -ItemType Directory -Path $dstLogs -Force | Out-Null }
                    $txt = Read-TailUtf8 $lf.FullName $MaxTextBytes
                    [System.IO.File]::WriteAllText((Join-Path $dstLogs $lf.Name), $txt, (New-Object System.Text.UTF8Encoding($false)))
                    $copiedLogs += $lf.Name
                } catch {}
            }
        }

        $cfgDir = Join-Path $ResolvedSaved 'Config\Windows'
        if (Test-Path -LiteralPath $cfgDir -PathType Container) {
            $dstCfg = Join-Path $StageRoot 'config'
            $cfgAllow = @('GameUserSettings.ini', 'Engine.ini', 'Game.ini', 'Input.ini', 'Scalability.ini')
            foreach ($cf in (Get-ChildItem -LiteralPath $cfgDir -Filter '*.ini' -File -ErrorAction SilentlyContinue)) {
                if ($cfgAllow -contains $cf.Name) {
                    try {
                        if (-not (Test-Path -LiteralPath $dstCfg)) { New-Item -ItemType Directory -Path $dstCfg -Force | Out-Null }
                        $txt = Read-TailUtf8 $cf.FullName $MaxTextBytes
                        [System.IO.File]::WriteAllText((Join-Path $dstCfg $cf.Name), $txt, (New-Object System.Text.UTF8Encoding($false)))
                        $copiedConfigs += $cf.Name
                    } catch {}
                }
            }
        }

        $crashDir = Join-Path $ResolvedSaved 'Crashes'
        if (Test-Path -LiteralPath $crashDir -PathType Container) {
            $dstCrash = Join-Path $StageRoot 'crashes'
            $folders = Get-ChildItem -LiteralPath $crashDir -Directory -ErrorAction SilentlyContinue |
                Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 3
            foreach ($cd in $folders) {
                foreach ($cf in (Get-ChildItem -LiteralPath $cd.FullName -File -ErrorAction SilentlyContinue)) {
                    if ($cf.Extension -ieq '.dmp') {
                        $skippedDmps += [ordered]@{ folder = $cd.Name; name = $cf.Name; bytes = $cf.Length }
                    } elseif ($cf.Name -ieq 'CrashContext.runtime-xml' -or $cf.Name -ieq 'Diagnostics.txt' -or $cf.Extension -ieq '.log' -or $cf.Extension -ieq '.ini') {
                        try {
                            $sub = Join-Path $dstCrash $cd.Name
                            if (-not (Test-Path -LiteralPath $sub)) { New-Item -ItemType Directory -Path $sub -Force | Out-Null }
                            $txt = Read-TailUtf8 $cf.FullName $MaxTextBytes
                            [System.IO.File]::WriteAllText((Join-Path $sub $cf.Name), $txt, (New-Object System.Text.UTF8Encoding($false)))
                            $copiedCrashTexts += "$($cd.Name)/$($cf.Name)"
                        } catch {}
                    }
                }
            }
        }
    }

    # 5. Recent Windows Application crash events mentioning Carnal_Instinct (best effort)
    $winEvents = @()
    try {
        $evts = Get-WinEvent -FilterHashtable @{ LogName = 'Application'; StartTime = (Get-Date).AddDays(-30) } -MaxEvents 400 -ErrorAction Stop |
            Where-Object { ($_.ProviderName -in @('Application Error', 'Windows Error Reporting')) -and ($_.Message -match 'Carnal_Instinct') } |
            Select-Object -First 10
        foreach ($ev in $evts) {
            $msg = Protect-Privacy ($ev.Message -replace '\r?\n', ' ')
            if ($msg.Length -gt 800) { $msg = $msg.Substring(0, 800) + '...' }
            $winEvents += [ordered]@{
                time_utc = $ev.TimeCreated.ToUniversalTime().ToString('o')
                provider = $ev.ProviderName
                event_id = $ev.Id
                message = $msg
            }
        }
    } catch {}

    # 6. Write player note, diagnostics.json, summary.txt
    if (-not [string]::IsNullOrWhiteSpace($PlayerNote)) {
        [System.IO.File]::WriteAllText((Join-Path $StageRoot 'player_note.txt'), (Protect-Privacy $PlayerNote) + "`n", (New-Object System.Text.UTF8Encoding($false)))
    }

    $diagObj = [ordered]@{
        schema_version = 1
        package = $PkgVersion
        exported_at_local = $NowLocal.ToString('o')
        exported_at_utc = $NowUtc.ToString('o')
        player_note = Protect-Privacy $PlayerNote
        game_dir = if ($ResolvedGame) { Protect-Privacy $ResolvedGame } else { $null }
        system = $sysInfo
        executable = $exeInfo
        installed_receipt_included = $receiptIncluded
        patch_check = $patchCheck
        extra_or_conflicting_mods = $extraMods
        paks_inventory = $paksInventory
        savegames_inventory_only = $saveInventory
        collected_logs = $copiedLogs
        collected_configs = $copiedConfigs
        collected_crash_texts = $copiedCrashTexts
        skipped_minidumps = $skippedDmps
        windows_crash_events = $winEvents
    }
    $diagJson = ($diagObj | ConvertTo-Json -Depth 6) + "`n"
    [System.IO.File]::WriteAllText((Join-Path $StageRoot 'diagnostics.json'), (Protect-Privacy $diagJson), (New-Object System.Text.UTF8Encoding($false)))

    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add('============================================================')
    $lines.Add('  Carnal Instinct 简体中文汉化 诊断报告摘要 (自动脱敏)')
    $lines.Add('============================================================')
    $lines.Add("版本       : $PkgVersion")
    $lines.Add("导出时间   : $($NowLocal.ToString('yyyy-MM-dd HH:mm:ss zzz')) (UTC: $($NowUtc.ToString('o')))")
    if (-not [string]::IsNullOrWhiteSpace($PlayerNote)) {
        $lines.Add("玩家备注   : $(Protect-Privacy $PlayerNote)")
    }
    $lines.Add("游戏目录   : $(if ($ResolvedGame) { Protect-Privacy $ResolvedGame } else { '未找到' })")
    $lines.Add("主程序校验 : $($exeInfo.match_status) (sha256=$($exeInfo.sha256))")
    $lines.Add("系统环境   : $($sysInfo.os_caption) / $($sysInfo.os_version) / $($sysInfo.culture) / UI=$($sysInfo.ui_culture)")
    $lines.Add("硬件配置   : $($sysInfo.cpu) / RAM=$($sysInfo.ram_gb) GB")
    foreach ($g in $sysInfo.gpus) {
        $lines.Add("显卡驱动   : $($g.name) (驱动 $($g.driver_version))")
    }
    $lines.Add('')
    $lines.Add('--- 汉化补丁核验 (对照 SHA256SUMS) ---')
    foreach ($pc in $patchCheck) {
        $lines.Add("  [$($pc.status)] $($pc.name) actual=$($pc.actual_sha256)")
    }
    $lines.Add('')
    $lines.Add("--- 疑似额外/冲突 Mod ($($extraMods.Count)) ---")
    foreach ($em in $extraMods) {
        $lines.Add("  [EXTRA_OR_CONFLICTING_MOD] $($em.rel_path) ($($em.bytes) B) sha256=$($em.sha256)")
    }
    $lines.Add('')
    $lines.Add("已收集日志     : $($copiedLogs.Count) ($($copiedLogs -join ', '))")
    $lines.Add("已收集配置     : $($copiedConfigs.Count) ($($copiedConfigs -join ', '))")
    $lines.Add("已收集崩溃文本 : $($copiedCrashTexts.Count) ($($copiedCrashTexts -join ', '))")
    $lines.Add("已跳过转储文件 : $($skippedDmps.Count) (.dmp 不导出，仅记录大小)")
    $lines.Add("存档清单数量   : $($saveInventory.Count) (不导出任何 .sav 文件)")
    $lines.Add("Windows 崩溃事件: $($winEvents.Count)")
    $lines.Add('============================================================')
    [System.IO.File]::WriteAllText((Join-Path $StageRoot 'summary.txt'), (Protect-Privacy (($lines -join "`r`n") + "`r`n")), (New-Object System.Text.UTF8Encoding($true)))

    if (Test-Path -LiteralPath $ZipPath) { Remove-Item -LiteralPath $ZipPath -Force }
    [System.IO.Compression.ZipFile]::CreateFromDirectory($StageRoot, $ZipPath, [System.IO.Compression.CompressionLevel]::Optimal, $false)

    $zipSha = (Get-FileHash -LiteralPath $ZipPath -Algorithm SHA256).Hash.ToLowerInvariant()
    $zipSize = (Get-Item -LiteralPath $ZipPath).Length
    Write-Host ''
    Write-Host '============================================================' -ForegroundColor Green
    Write-Host "  [导出完成] 诊断日志已生成：$ZipPath"
    Write-Host "  文件大小  : $zipSize 字节"
    Write-Host "  SHA-256   : $zipSha"
    Write-Host "  主程序    : $($exeInfo.match_status) | 冲突Mod: $($extraMods.Count) | 日志: $($copiedLogs.Count) | 崩溃文本: $($copiedCrashTexts.Count)"
    Write-Host '  请将此 .zip 压缩包直接发送给汉化维护者分析。'
    Write-Host '============================================================' -ForegroundColor Green

    if (-not $NonInteractive) {
        try { Start-Process -FilePath 'explorer.exe' -ArgumentList "/select,`"$ZipPath`"" | Out-Null } catch {}
    }
    exit 0
} finally {
    $ErrorActionPreference = 'Continue'
    if (Test-Path -LiteralPath $StageRoot) {
        Start-Sleep -Milliseconds 150
        try { Remove-Item -LiteralPath $StageRoot -Recurse -Force -ErrorAction SilentlyContinue } catch {}
    }
}
