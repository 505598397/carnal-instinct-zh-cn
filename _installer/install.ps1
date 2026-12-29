param(
    [Parameter(Position = 0)]
    [string]$GameDir = '',
    [switch]$NonInteractive,
    [switch]$AllowMismatch
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$PkgRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$SumsPath = Join-Path $PkgRoot 'SHA256SUMS'
$ExpectedRelExe = 'Carnal_Instinct_UE5\Binaries\Win64\Carnal_Instinct_UE5-Win64-Shipping.exe'
$ExpectedExeSha256 = '2727c215a91867e0ae150b5d35cb42ca49293d6cc3183ac347572b67cf0e6949'
$ReceiptName = '.ci-zh-installed.json'
$PatchFilePattern = '^pakchunk\d+-Independent.*_P\.(pak|utoc|ucas)$'

function Read-PatchManifest([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "缺少校验清单文件：$Path（请先完整解压压缩包再运行）"
    }
    $items = New-Object System.Collections.Generic.List[object]
    foreach ($rawLine in (Get-Content -LiteralPath $Path -Encoding UTF8)) {
        $line = $rawLine.Trim()
        if ([string]::IsNullOrWhiteSpace($line)) { continue }
        if ($line -notmatch '^([0-9a-fA-F]{64})\s+\*?(patch/Carnal_Instinct_UE5/Content/Paks/[^\\/]+)$') {
            throw "SHA256SUMS 中存在无法识别的行：$line"
        }
        $hash = $matches[1].ToLowerInvariant()
        $rel = $matches[2].Replace('/', '\')
        $name = Split-Path -Leaf $rel
        if ($name -notmatch $PatchFilePattern) {
            throw "SHA256SUMS 包含非预期文件名：$name"
        }
        $items.Add([PSCustomObject]@{
            Name = $name
            RelPath = $rel
            Sha256 = $hash
        })
    }
    if ($items.Count -eq 0) {
        throw "SHA256SUMS 中没有可安装的补丁文件。"
    }
    return $items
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

Write-Host '============================================================'
Write-Host '  Carnal Instinct 简体中文汉化 一键安装工具'
Write-Host '  适用：Steam Build v0.7.95.16435 / UE 5.5.4 (CL-40574608)'
Write-Host '  说明：零修改游戏原始文件，可随时一键彻底卸载'
Write-Host '============================================================'
Write-Host ''

$PatchItems = Read-PatchManifest $SumsPath

$ResolvedGame = $null
if ($GameDir) {
    $cleaned = $GameDir.Trim().Trim('"')
    if (Test-CiGameRoot $cleaned) {
        $ResolvedGame = (Resolve-Path -LiteralPath $cleaned).Path
    } elseif (Test-Path -LiteralPath (Join-Path $cleaned 'Carnal_Instinct_UE5-Win64-Shipping.exe') -PathType Leaf) {
        $back = Resolve-Path -LiteralPath (Join-Path $cleaned '..\..\..') -ErrorAction SilentlyContinue
        if ($back -and (Test-CiGameRoot $back.Path)) { $ResolvedGame = $back.Path }
    }
    if (-not $ResolvedGame) {
        throw "指定目录中未找到 $ExpectedRelExe ：$cleaned"
    }
} else {
    $AutoFound = Find-CiGameRoot
    if ($AutoFound) {
        Write-Host "已自动检测到游戏目录：$AutoFound"
        if ($NonInteractive) {
            $ResolvedGame = $AutoFound
        } else {
            $ans = Read-Host '按 Enter 使用此目录，输入 N 可手动选择其他目录'
            if ($ans -match '^[Nn]') {
                $ResolvedGame = Pick-FolderDialog '请选择包含 Carnal_Instinct_UE5 文件夹的游戏根目录'
            } else {
                $ResolvedGame = $AutoFound
            }
        }
    } elseif (-not $NonInteractive) {
        Write-Host '未自动检测到游戏目录，请在弹窗中选择游戏根目录...'
        $ResolvedGame = Pick-FolderDialog '请选择包含 Carnal_Instinct_UE5 文件夹的游戏根目录'
    }
}

if (-not $ResolvedGame -or -not (Test-CiGameRoot $ResolvedGame)) {
    throw "未选择有效的游戏根目录（必须包含 $ExpectedRelExe）。"
}

$Running = Get-Process -Name 'Carnal_Instinct_UE5-Win64-Shipping' -ErrorAction SilentlyContinue
if ($Running) {
    throw "检测到游戏正在运行（PID: $($Running.Id -join ', ')），请先完全关闭游戏后再安装。"
}

$ExePath = Join-Path $ResolvedGame $ExpectedRelExe
$ExeSha256 = (Get-FileHash -LiteralPath $ExePath -Algorithm SHA256).Hash.ToLowerInvariant()
Write-Host "游戏目录 : $ResolvedGame"
Write-Host "主程序   : $ExeSha256"

if ($ExeSha256 -ne $ExpectedExeSha256) {
    Write-Host ''
    Write-Host '[警告] 主程序 SHA-256 与 Steam Build v0.7.95.16435 基线不一致！' -ForegroundColor Yellow
    if ($NonInteractive) {
        if (-not $AllowMismatch) {
            throw '非交互模式下主程序哈希不匹配，已中止安装（演练可加 -AllowMismatch）。'
        }
    } else {
        $cont = Read-Host '仍要继续安装吗？(y/N)'
        if ($cont -notmatch '^[Yy]') {
            Write-Host '已取消安装。'
            exit 0
        }
    }
} else {
    Write-Host '[校验通过] 主程序 SHA-256 完全匹配 Steam Build v0.7.95.16435 基线。' -ForegroundColor Green
}

$PaksDir = Join-Path $ResolvedGame 'Carnal_Instinct_UE5\Content\Paks'
if (-not (Test-Path -LiteralPath $PaksDir -PathType Container)) {
    throw "缺少 Paks 目录：$PaksDir"
}

# 先验证源补丁文件完整性
foreach ($item in $PatchItems) {
    $src = Join-Path $PkgRoot $item.RelPath
    if (-not (Test-Path -LiteralPath $src -PathType Leaf)) {
        throw "补丁文件缺失：$src"
    }
    $srcSha = (Get-FileHash -LiteralPath $src -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($srcSha -ne $item.Sha256) {
        throw "源补丁 SHA-256 校验失败：$($item.Name) (actual=$srcSha expected=$($item.Sha256))"
    }
}

# 移除旧的 Independent 补丁（绝不触碰原始游戏 pakchunk0~1014 / global.* / 存档）
Get-ChildItem -LiteralPath $PaksDir -File -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -match $PatchFilePattern } |
    ForEach-Object { Remove-Item -LiteralPath $_.FullName -Force }

$InstalledList = @()
foreach ($item in $PatchItems) {
    $src = Join-Path $PkgRoot $item.RelPath
    $dst = Join-Path $PaksDir $item.Name
    Copy-Item -LiteralPath $src -Destination $dst -Force
    $actual = (Get-FileHash -LiteralPath $dst -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($actual -ne $item.Sha256) {
        throw "复制后 SHA-256 校验失败：$($item.Name) (actual=$actual expected=$($item.Sha256))"
    }
    $InstalledList += [ordered]@{
        name = $item.Name
        sha256 = $actual
        bytes = (Get-Item -LiteralPath $dst).Length
    }
}

$ReceiptPath = Join-Path $PaksDir $ReceiptName
$Receipt = [ordered]@{
    source = 'SHA256SUMS'
    exe_sha256 = $ExeSha256
    installed_at_utc = (Get-Date).ToUniversalTime().ToString('o')
    files = $InstalledList
}
[System.IO.File]::WriteAllText($ReceiptPath, ($Receipt | ConvertTo-Json -Depth 4) + "`n", (New-Object System.Text.UTF8Encoding($false)))

Write-Host ''
Write-Host '============================================================' -ForegroundColor Green
Write-Host "  [安装完成] 已安装 $($PatchItems.Count) 个补丁文件（SHA-256 全数校验通过）"
Write-Host "  回执文件 : $ReceiptPath"
Write-Host '  卸载方式 : 双击本包中的「一键卸载汉化.bat」'
Write-Host '============================================================' -ForegroundColor Green
exit 0
