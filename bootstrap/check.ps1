#Requires -Version 5.1
# 只体检不安装。agent 先跑这个，再按缺失项决定动作。
& (Join-Path $PSScriptRoot 'setup.ps1') -Check
exit $LASTEXITCODE
