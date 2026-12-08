#Requires -Version 5.1
<#
.SYNOPSIS
  Neovim 配置的一键环境准备（Windows + MSYS2）。
.DESCRIPTION
  幂等：已经装好的不会重装。加 -Check 只体检、不安装。
  工具链统一走 MSYS2 的 UCRT64（gcc / clangd / ripgrep / fd / cmake），
  只有 git / neovim / neovide 用 winget。字体不装，只报告。
  退出码 0 = 环境就绪，1 = 还有缺项（看 MISS / FAIL 行）。
.EXAMPLE
  powershell -NoProfile -ExecutionPolicy Bypass -File bootstrap/setup.ps1 -Check
  powershell -NoProfile -ExecutionPolicy Bypass -File bootstrap/setup.ps1
#>
[CmdletBinding()]
param(
  [switch]$Check
)

$ErrorActionPreference = 'Stop'
$script:failed = 0
$ConfigDir = Split-Path -Parent $PSScriptRoot
$Msys2Root = 'C:\msys64'
$UcrtBin = Join-Path $Msys2Root 'ucrt64\bin'

function Report([string]$state, [string]$name, [string]$detail) {
  Write-Host ('{0,-5} {1,-18} {2}' -f $state, $name, $detail)
}

function Get-Exe([string]$name) {
  $c = Get-Command $name -ErrorAction SilentlyContinue
  if ($c) { return $c.Source }
  return $null
}

# winget 是 WindowsApps 下的执行别名。agent 的 shell 经常没有这一段 PATH，
# 但 exe 确实存在，所以这里按已知位置兜底，避免误报「没有 winget」。
function Get-Winget {
  $c = Get-Command winget -ErrorAction SilentlyContinue
  if ($c) { return $c.Source }
  $candidates = @(
    (Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps\winget.exe'),
    (Join-Path $env:ProgramFiles 'WindowsApps\winget.exe')
  )
  foreach ($p in $candidates) { if ($p -and (Test-Path $p)) { return $p } }
  return $null
}

function Want([string]$wingetId, [string]$exe, [string]$label) {
  $found = Get-Exe $exe
  if ($found) { Report 'OK' $label $found; return }
  if ($Check) {
    Report 'MISS' $label ('winget install --id {0} -e' -f $wingetId)
    $script:failed++
    return
  }
  $winget = Get-Winget
  if (-not $winget) {
    Report 'FAIL' $label ('没有 winget，手动装：{0}' -f $wingetId)
    $script:failed++
    return
  }
  Report 'INST' $label $wingetId
  & $winget install --id $wingetId -e --accept-package-agreements --accept-source-agreements --disable-interactivity | Out-Null
  $after = Get-Exe $exe
  if ($after) { Report 'OK' $label $after }
  else { Report 'FAIL' $label '装完仍找不到，重开一个终端再跑'; $script:failed++ }
}

# MSYS2 UCRT64 工具链。这是作者所有机器的标准做法：
# gcc/clangd/rg/fd/cmake 全部来自同一个 pacman 源，不跟 winget 版混用。
$Msys2Packages = @(
  'mingw-w64-ucrt-x86_64-gcc',
  'mingw-w64-ucrt-x86_64-clang-tools-extra',
  'mingw-w64-ucrt-x86_64-ripgrep',
  'mingw-w64-ucrt-x86_64-fd',
  'mingw-w64-ucrt-x86_64-cmake',
  'mingw-w64-ucrt-x86_64-ninja',
  'mingw-w64-ucrt-x86_64-pkgconf'
)

function Ensure-Msys2 {
  $pacman = Join-Path $Msys2Root 'usr\bin\pacman.exe'
  if (-not (Test-Path $pacman)) {
    if ($Check) { Report 'MISS' 'msys2' 'winget install --id MSYS2.MSYS2 -e'; $script:failed++; return }
    $winget = Get-Winget
    if (-not $winget) { Report 'FAIL' 'msys2' '没有 winget，手动装 MSYS2 到 C:\msys64'; $script:failed++; return }
    Report 'INST' 'msys2' 'MSYS2.MSYS2'
    & $winget install --id MSYS2.MSYS2 -e --accept-package-agreements --accept-source-agreements --disable-interactivity | Out-Null
  }
  if (-not (Test-Path $pacman)) { Report 'FAIL' 'msys2' '找不到 C:\msys64\usr\bin\pacman.exe'; $script:failed++; return }
  Report 'OK' 'msys2' $Msys2Root

  # 只装缺的：pacman -Q 离线查，装齐了就不碰网络
  $missing = @()
  foreach ($p in $Msys2Packages) {
    & $pacman -Q $p *> $null
    if ($LASTEXITCODE -ne 0) { $missing += $p }
  }
  if ($missing.Count -eq 0) {
    Report 'OK' 'msys2 包' ('全部已装（{0} 个）' -f $Msys2Packages.Count)
  } elseif ($Check) {
    Report 'MISS' 'msys2 包' ($missing -join ', ')
    $script:failed++
  } else {
    Report 'INST' 'msys2 包' ($missing -join ', ')
    & $pacman -S --needed --noconfirm @missing | Out-Null
    if ($LASTEXITCODE -ne 0) { Report 'FAIL' 'msys2 包' 'pacman 装失败，先手动跑一次 pacman -Syu'; $script:failed++ }
  }

  # PATH：只加 ucrt64\bin。绝对不能加 C:\msys64\usr\bin —— 那里的 find/sort/bash/link
  # 会盖掉 Windows 自带命令和 MSVC 工具链，是 MSYS2 最经典的踩坑点。
  $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
  if ($userPath -and $userPath.Contains($UcrtBin)) {
    Report 'OK' 'PATH ucrt64' '已在用户 PATH 中'
  } elseif ($Check) {
    Report 'MISS' 'PATH ucrt64' ('需要把 {0} 加进用户 PATH' -f $UcrtBin)
    $script:failed++
  } else {
    $newPath = if ([string]::IsNullOrEmpty($userPath)) { $UcrtBin } else { $userPath.TrimEnd(';') + ';' + $UcrtBin }
    [Environment]::SetEnvironmentVariable('Path', $newPath, 'User')
    Report 'OK' 'PATH ucrt64' ('已加入用户 PATH，重开终端生效：' + $UcrtBin)
  }
  if ($env:Path -notlike ('*' + $UcrtBin + '*')) { $env:Path = $UcrtBin + ';' + $env:Path }
}

function Report-Font {
  # 字体不在打包范围内：这里只报告现状，不下载、不安装、不计入失败。
  # 没有 Nerd Font 不影响任何功能，只是 Neovide 里图标会显示成方框。
  $reg = 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts'
  $have = $null
  if (Test-Path $reg) {
    $have = (Get-ItemProperty $reg).PSObject.Properties |
      Where-Object { $_.Name -like 'FiraCode*' } |
      Select-Object -First 1
  }
  if ($have) { Report 'OK' 'FiraCode NF' $have.Name }
  else { Report 'INFO' 'FiraCode NF' '未安装，不影响功能；字体自行安装，不在打包范围' }
}

Write-Host '== 编辑器本体 =='
Want 'Git.Git' 'git' 'git'
Want 'Neovim.Neovim' 'nvim' 'neovim'
Want 'Neovide.Neovide' 'neovide' 'neovide'

Write-Host '== MSYS2 工具链（UCRT64）=='
Ensure-Msys2

Write-Host '== 命令行工具 =='
foreach ($tool in @('rg', 'fd', 'cc', 'clangd', 'cmake')) {
  $path = Get-Exe $tool
  if ($path) { Report 'OK' $tool $path }
  else { Report 'MISS' $tool ('来自 MSYS2：pacman -S ' + ($Msys2Packages -join ' ')); $script:failed++ }
}

Report-Font

Write-Host '== neovim 版本 =='
$nvim = Get-Exe 'nvim'
if ($nvim) {
  $line = (& $nvim --version | Select-Object -First 1)
  if ($line -match 'v(\d+)\.(\d+)') {
    $maj = [int]$Matches[1]; $min = [int]$Matches[2]
    if ($maj -gt 0 -or $min -ge 11) { Report 'OK' 'nvim' $line.Trim() }
    else { Report 'FAIL' 'nvim' ('需要 >= 0.11，当前 ' + $line.Trim()); $script:failed++ }
  }
}

if (-not $Check -and $nvim) {
  Write-Host ''
  Write-Host '== lazy.nvim 同步插件（首次会拉几百 MB）=='
  & $nvim --headless '+Lazy! sync' '+qa!'
  Write-Host ''
  Write-Host '== 冒烟测试 =='
  Push-Location $ConfigDir
  & $nvim --headless -c 'luafile bootstrap/smoke.lua' -c 'qa!'
  $code = $LASTEXITCODE
  Pop-Location
  if ($code -ne 0) { $script:failed++ }
}

Write-Host ''
if ($script:failed -eq 0) {
  Write-Host '环境就绪。'
  exit 0
}
Write-Host ('{0} 项待处理，见上面 MISS/FAIL 行。' -f $script:failed)
exit 1
