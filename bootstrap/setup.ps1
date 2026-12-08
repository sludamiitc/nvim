#Requires -Version 5.1
<#
.SYNOPSIS
  Neovim 配置的一键环境准备（Windows）。
.DESCRIPTION
  幂等：已经装好的不会重装。加 -Check 只体检、不安装，适合 agent 先跑一遍再决定动什么。
  退出码 0 = 环境就绪，1 = 还有缺项（缺什么看输出里 MISS / FAIL 那几行）。
.EXAMPLE
  pwsh -File bootstrap/setup.ps1 -Check
  pwsh -File bootstrap/setup.ps1
  pwsh -File bootstrap/setup.ps1 -WithClangd
#>
[CmdletBinding()]
param(
  [switch]$Check,
  [switch]$WithClangd
)

$ErrorActionPreference = 'Stop'
$script:failed = 0
$ConfigDir = Split-Path -Parent $PSScriptRoot

function Report([string]$state, [string]$name, [string]$detail) {
  Write-Host ('{0,-5} {1,-18} {2}' -f $state, $name, $detail)
}

function Get-Exe([string]$name) {
  $c = Get-Command $name -ErrorAction SilentlyContinue
  if ($c) { return $c.Source }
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
  if (-not (Get-Exe 'winget')) {
    Report 'FAIL' $label ('没有 winget，手动装：{0}' -f $wingetId)
    $script:failed++
    return
  }
  Report 'INST' $label $wingetId
  & winget install --id $wingetId -e --accept-package-agreements --accept-source-agreements --disable-interactivity | Out-Null
  $after = Get-Exe $exe
  if ($after) { Report 'OK' $label $after }
  else { Report 'FAIL' $label '装完仍找不到，重开一个终端再跑'; $script:failed++ }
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

Write-Host '== 外部命令 =='
Want 'Git.Git' 'git' 'git'
Want 'Neovim.Neovim' 'nvim' 'neovim'
Want 'BurntSushi.ripgrep.MSVC' 'rg' 'ripgrep'
Want 'sharkdp.fd' 'fd' 'fd'
Want 'Neovide.Neovide' 'neovide' 'neovide'

if ($WithClangd) {
  Want 'LLVM.LLVM' 'clangd' 'clangd'
} else {
  $c = Get-Exe 'clangd'
  if ($c) { Report 'OK' 'clangd (可选)' $c }
  else { Report 'SKIP' 'clangd (可选)' 'C/C++ 语义高亮；需要时加 -WithClangd' }
}

$cc = Get-Exe 'cc'; if (-not $cc) { $cc = Get-Exe 'gcc' }; if (-not $cc) { $cc = Get-Exe 'clang' }
if ($cc) { Report 'OK' 'C 编译器' $cc }
elseif ($Check) { Report 'MISS' 'C 编译器' 'treesitter 编 parser 要用：LLVM.LLVM 或 MSYS2 gcc'; $script:failed++ }
else { Report 'FAIL' 'C 编译器' '缺它 treesitter 装不上 parser'; $script:failed++ }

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
