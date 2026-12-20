<#
.SYNOPSIS
  自动将本地编译好的未签名鸿蒙 .hap 上传至对应版本的 GitHub Release Assets。
.EXAMPLE
  .\scripts\publish_hap.ps1
  .\scripts\publish_hap.ps1 -Tag V1.1.3
#>
param(
  [string]$Tag = "",
  [string]$Repo = "tht1619009395-code/TongJiDaily"
)

$ErrorActionPreference = "Stop"
$ProjectDir = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
Set-Location $ProjectDir

# 查找 gh 可执行文件
$GhExe = Get-Command gh -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source
if (-not $GhExe) {
  $GhExe = @(
    "C:\Program Files\GitHub CLI\gh.exe",
    "$env:LOCALAPPDATA\Programs\GitHub CLI\gh.exe"
  ) | Where-Object { Test-Path $_ } | Select-Object -First 1
}
if (-not $GhExe) {
  Write-Error "未检测到 GitHub CLI (gh)，请先运行：winget install --id GitHub.cli -e"
  exit 1
}

# 自动读取 Windows 系统代理
$reg = Get-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings" -ErrorAction SilentlyContinue
if ($reg -and $reg.ProxyEnable -eq 1 -and $reg.ProxyServer) {
  $p = $reg.ProxyServer.Trim()
  if ($p -notmatch "^https?://") { $p = "http://$p" }
  $env:HTTP_PROXY = $p
  $env:HTTPS_PROXY = $p
}

if (-not $Tag) {
  $AppJsonRaw = Get-Content (Join-Path $ProjectDir "AppScope\app.json5") -Raw
  $m = [regex]::Match($AppJsonRaw, '"versionName"\s*:\s*"([^"]+)"')
  if (-not $m.Success) { Write-Error "无法读取版本号"; exit 1 }
  $Tag = "V$($m.Groups[1].Value)"
}

$HapPath = Join-Path $ProjectDir "dist\TJInterKnot_HarmonyOS_$Tag-unsigned.hap"
if (-not (Test-Path $HapPath)) {
  $Fallback = Join-Path $ProjectDir "entry\build\default\outputs\default\entry-default-unsigned.hap"
  if (Test-Path $Fallback) {
    New-Item -ItemType Directory -Force -Path (Join-Path $ProjectDir "dist") | Out-Null
    Copy-Item -Force $Fallback $HapPath
  } else {
    Write-Error "未找到未签名 HAP：$HapPath，请先运行 .\build.ps1"
    exit 1
  }
}

Write-Host "== 上传 $HapPath 至 GitHub Release $Tag ($Repo) ==" -ForegroundColor Cyan

# 若对应 Release 尚未创建（例如 Actions 刚启动），则先创建 Release，否则直接追加/覆盖资产
$prevEap = $ErrorActionPreference
$ErrorActionPreference = "Continue"
& $GhExe release view $Tag --repo $Repo 2>&1 | Out-Null
$viewExit = $LASTEXITCODE
$ErrorActionPreference = $prevEap
if ($viewExit -ne 0) {
  Write-Host "Release $Tag 尚未创建，正在自动创建并上传 HAP..." -ForegroundColor Yellow
  & $GhExe release create $Tag $HapPath --repo $Repo --title "$Tag — 同济绳网（TJ Inter-Knot）HarmonyOS & Android 双端统一版本" --generate-notes
} else {
  & $GhExe release upload $Tag $HapPath --repo $Repo --clobber
}

if ($LASTEXITCODE -ne 0) {
  Write-Error "上传失败（请确认已执行 gh auth login 登录 GitHub）"
  exit $LASTEXITCODE
}

Write-Host "== 上传成功！查看 Release：https://github.com/$Repo/releases/tag/$Tag ==" -ForegroundColor Green
