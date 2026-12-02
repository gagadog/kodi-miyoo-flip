# 部署 package/Kodi 到 Miyoo Flip SD 卡
# 用法（Windows PowerShell）:
#   $env:MIYOO_SERIAL = '你的设备序列号'    # adb devices 里看到的
#   .\scripts\deploy.ps1
# 需要先跑过 scripts/package.sh 生成 /home/wang/miyoo-kodi/package/Kodi
param([string]$Serial = $env:MIYOO_SERIAL)
$ErrorActionPreference = 'Stop'
if (-not $Serial) { throw '请先设置 MIYOO_SERIAL 环境变量（adb devices 里的序列号）' }
$Repo = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$Out = Join-Path $Repo 'out'
$Tar = Join-Path $Out 'Kodi.tar'
New-Item -ItemType Directory -Force -Path $Out | Out-Null

Write-Host '== 打包（WSL） =='
$RepoWsl = ($Repo -replace '^([A-Za-z]):', '/mnt/$1').ToLower() -replace '\\', '/'
wsl -d Ubuntu-24.04 -e bash -lc "tar -h --hard-dereference -C /home/wang/miyoo-kodi/package -cf '$RepoWsl/out/Kodi.tar' Kodi"
if ($LASTEXITCODE -ne 0) { throw 'tar failed' }

Write-Host '== 推送 =='
adb -s $Serial push $Tar /tmp/Kodi.tar
if ($LASTEXITCODE -ne 0) { throw 'adb push failed' }

Write-Host '== 解压到 /mnt/SDCARD/App =='
adb -s $Serial shell "rm -rf /mnt/SDCARD/App/Kodi; mkdir -p /mnt/SDCARD/App; tar -C /mnt/SDCARD/App -xf /tmp/Kodi.tar; chmod 755 /mnt/SDCARD/App/Kodi/launch.sh /mnt/SDCARD/App/Kodi/kodi.bin; ls -l /mnt/SDCARD/App/Kodi | head -20"
Write-Host '== done =='
