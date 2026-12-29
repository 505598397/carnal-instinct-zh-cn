param(
    [Parameter(Position = 0)]
    [string]$GameDir = '',
    [switch]$NonInteractive
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$PkgRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$ReceiptName = '.ci-zh-installed.json'
$PatchFilePattern = '^pakchunk\d+-Independent.*_P\.(pak|utoc|ucas)$'

function Test-CiInstalled([string]$Candidate) {
    if ([string]::IsNullOrWhiteSpace($Candidate)) { return $false }
    $cleaned = $Candidate.Trim().Trim('"')
    $paks = Join-Path $cleaned 'Carnal_Instinct_UE5\Content\Paks'
    if (-not (Test-Path -LiteralPath $paks -PathType Container)) { return $false }
    if (Test-Path -LiteralPath (Join-Path $paks $ReceiptName) -PathType Leaf) { return $true }
    $hits = Get-ChildItem -LiteralPath $paks -File -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -match $PatchFilePattern }
    return ($hits.Count -gt 0)
}

function Find-InstalledRoot {
    $candidates = New-Object System.Collections.Generic.List[string]
    $candidates.Add($PkgRoot)
    $p = Split-Path -Parent $PkgRoot
    if ($p) {
        $candidates.Add($p)
        $candidates.Add((Join-Path $p 'CarnalInstinct'))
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
        if (Test-CiInstalled $c) { return (Resolve-Path -LiteralPath $c).Path }
    }
    return $null
}

$ResolvedGame = $null
if ($GameDir) {
    $ResolvedGame = $GameDir.Trim().Trim('"')
} else {
    $ResolvedGame = Find-InstalledRoot
    if (-not $ResolvedGame -and -not $NonInteractive) {
        Add-Type -AssemblyName System.Windows.Forms
        $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
        $dlg.Description = '请选择已安装汉化的 CarnalInstinct 游戏根目录'
        if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
            $ResolvedGame = $dlg.SelectedPath
        }
    }
}

if (-not $ResolvedGame -or -not (Test-Path -LiteralPath $ResolvedGame -PathType Container)) {
    throw '未找到有效的游戏目录。'
}

$Running = Get-Process -Name 'Carnal_Instinct_UE5-Win64-Shipping' -ErrorAction SilentlyContinue
if ($Running) {
    throw "检测到游戏正在运行（PID: $($Running.Id -join ', ')），请先完全关闭游戏后再卸载。"
}

$PaksDir = Join-Path $ResolvedGame 'Carnal_Instinct_UE5\Content\Paks'
if (-not (Test-Path -LiteralPath $PaksDir -PathType Container)) {
    throw "缺少 Paks 目录：$PaksDir"
}

if (-not $NonInteractive) {
    $ans = Read-Host "确认从 $ResolvedGame 卸载汉化？游戏原始文件与存档不会被修改 (y/N)"
    if ($ans -notmatch '^[Yy]') { Write-Host '已取消卸载。'; exit 0 }
}

$removed = 0
Get-ChildItem -LiteralPath $PaksDir -File -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -match $PatchFilePattern } |
    ForEach-Object {
        Remove-Item -LiteralPath $_.FullName -Force
        Write-Host "  已移除: $($_.Name)"
        $removed++
    }

$ReceiptPath = Join-Path $PaksDir $ReceiptName
if (Test-Path -LiteralPath $ReceiptPath -PathType Leaf) {
    Remove-Item -LiteralPath $ReceiptPath -Force
    Write-Host "  已移除: $ReceiptName"
}

Write-Host ''
Write-Host "[完成] 汉化已彻底卸载（移除 $removed 个补丁文件），游戏原文件与存档零改动。" -ForegroundColor Green
exit 0
