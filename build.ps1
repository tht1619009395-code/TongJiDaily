<#
.SYNOPSIS
  一键构建「同济绳网」(TongJiDaily_HMOS) V1.0.3 的 HarmonyOS HAP 安装包。
.DESCRIPTION
  自动查找本机安装的 DevEco Studio 或 HarmonyOS Command Line Tools，
  执行 ohpm install 与 hvigorw assembleHap，并将产物复制到 dist\TongJiDaily_V1.0.3.hap。
.EXAMPLE
  .\build.ps1
  .\build.ps1 -DevEcoHome "D:\Program Files\Huawei\DevEco Studio"
#>
param(
  [string]$DevEcoHome = "",
  [switch]$Clean
)

$ErrorActionPreference = "Stop"
$ProjectDir = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $ProjectDir

$Candidates = @(
  $DevEcoHome,
  $env:DEVECO_HOME,
  "C:\Program Files\Huawei\DevEco Studio",
  "D:\Program Files\Huawei\DevEco Studio",
  "C:\DevEco Studio",
  "D:\DevEco Studio"
) | Where-Object { $_ -and (Test-Path $_) }

$FoundHome = $null
foreach ($c in $Candidates) {
  if (Test-Path (Join-Path $c "tools\hvigor\bin\hvigorw.bat")) {
    $FoundHome = $c
    break
  }
}

if (-not $FoundHome) {
  Write-Error @"
未检测到 DevEco Studio（需要 5.1.0+ 及 HarmonyOS SDK API 18-23）。
请先从华为开发者联盟安装 DevEco Studio：
  https://developer.huawei.com/consumer/cn/deveco-studio/
安装后，可在 DevEco Studio 打开本目录配置自动签名（File -> Project Structure -> Signing Configs），
然后重新运行：.\build.ps1 -DevEcoHome "<DevEco Studio 安装路径>"
"@
  exit 1
}

$Hvigorw = Join-Path $FoundHome "tools\hvigor\bin\hvigorw.bat"
$Ohpm = Join-Path $FoundHome "tools\ohpm\bin\ohpm.bat"
$JbrBin = Join-Path $FoundHome "jbr\bin"

$env:DEVECO_SDK_HOME = Join-Path $FoundHome "sdk"
$env:JAVA_HOME = Join-Path $FoundHome "jbr"
$env:PATH = "$JbrBin;$env:PATH"

Write-Host "== 使用 DevEco Studio: $FoundHome ==" -ForegroundColor Cyan

if (Test-Path $Ohpm) {
  Write-Host "== 安装 OHPM 依赖 ==" -ForegroundColor Cyan
  & $Ohpm install --all
}

$BuildArgs = @()
if ($Clean) { $BuildArgs += "clean" }
$BuildArgs += @("--mode", "module", "-p", "module=entry@default", "-p", "product=default", "-p", "debuggable=true", "assembleHap")

$AppJsonRaw = Get-Content (Join-Path $ProjectDir "AppScope\app.json5") -Raw
$VersionMatch = [regex]::Match($AppJsonRaw, '"versionName"\s*:\s*"([^"]+)"')
$AppVersion = if ($VersionMatch.Success) { $VersionMatch.Groups[1].Value } else { "1.0.4" }

Write-Host "== 开始编译 HAP (V$AppVersion) ==" -ForegroundColor Cyan
& $Hvigorw @BuildArgs
if ($LASTEXITCODE -ne 0) {
  Write-Warning "构建失败，尝试停用 daemon 并以 --no-daemon 重试..."
  & $Hvigorw --stop-daemon
  & $Hvigorw --no-daemon @BuildArgs
  if ($LASTEXITCODE -ne 0) {
    Write-Error "HAP 编译失败（退出码 $LASTEXITCODE）。请检查 build-profile.json5 中是否已配置签名信息（signingConfigs）。"
    exit $LASTEXITCODE
  }
}

$SignedHap = Join-Path $ProjectDir "entry\build\default\outputs\default\entry-default-signed.hap"
$UnsignedHap = Join-Path $ProjectDir "entry\build\default\outputs\default\entry-default-unsigned.hap"
$DistDir = Join-Path $ProjectDir "dist"
New-Item -ItemType Directory -Force -Path $DistDir | Out-Null

if (Test-Path $UnsignedHap) {
  $UnsignedOut = Join-Path $DistDir "TJInterKnot_HarmonyOS_V$AppVersion-unsigned.hap"
  Copy-Item -Force $UnsignedHap $UnsignedOut
  Write-Host "未签名包（供小白调试助手 / GitHub Release Assets）: $UnsignedOut" -ForegroundColor Cyan
}

if (Test-Path $SignedHap) {
  $OutFile = Join-Path $DistDir "TJInterKnot_HarmonyOS_V$AppVersion-signed.hap"
  Copy-Item -Force $SignedHap $OutFile
  Copy-Item -Force $SignedHap (Join-Path $DistDir "TongJiDaily_V$AppVersion-signed.hap")
  Write-Host "== 构建成功（已签名，可直接 hdc install 安装）==" -ForegroundColor Green
  Write-Host "产物路径: $OutFile" -ForegroundColor Green
} elseif (Test-Path $UnsignedHap) {
  $OutFile = Join-Path $DistDir "TJInterKnot_HarmonyOS_V$AppVersion-unsigned.hap"
  Write-Host "== 构建成功（未签名，需在 DevEco Studio 配置自动签名或用小白调试助手安装）==" -ForegroundColor Yellow
  Write-Host "产物路径: $OutFile" -ForegroundColor Yellow
} else {
  Write-Error "编译返回成功但未找到 .hap 产物，请检查 entry\build\default\outputs\default\"
  exit 1
}
