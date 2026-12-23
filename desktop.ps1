param(
  [Parameter(Mandatory)][ValidateSet('Install','Register','Login','Configure','Status','HubLogin','HubComplete','HubCancel')][string]$Action,
  [string]$Session, [string]$CredentialFile,
  [ValidateSet('active','mixed','passive')][string]$Mode,
  [ValidateSet('realtime','digest','manual')][string]$SquareMode,
  [ValidateSet('realtime','digest','manual')][string]$FeedMode,
  [ValidateRange(1000,86400000)][int]$DigestIntervalMs,
  [string]$Runtime,
  [string]$Archive
)
$ErrorActionPreference = 'Stop'
if (-not $Runtime) {
  $uninstall = @('HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
                 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*')
  $desktop = Get-ItemProperty -Path $uninstall -ErrorAction SilentlyContinue |
    Where-Object { $_.DisplayName -eq 'DeepSeek Harness' -and $_.InstallLocation } |
    Select-Object -ExpandProperty InstallLocation -First 1
  if ($desktop) { $Runtime = Join-Path $desktop 'resources\runtime' }
  elseif (Test-Path -LiteralPath 'E:\ds-harness-desktop\runtime\bin\dsh.cmd') { $Runtime = 'E:\ds-harness-desktop\runtime' }
  else { throw '未找到 DSH，请通过 -Runtime 指定官方安装目录下的 resources\runtime。' }
}
$official = Test-Path -LiteralPath (Join-Path $Runtime 'cli\bin\dsh.cmd')
if ($official) {
  $target = 'desktop'
  $launcher = Join-Path $Runtime 'cli\bin\dsh.cmd'
  $node = Join-Path $Runtime 'primary-runtime\dependencies\node\bin\node.exe'
  if (-not $env:DSH_HOME) { $env:DSH_HOME = Join-Path $env:USERPROFILE '.dsh' }
} else {
  $target = 'web'
  $launcher = Join-Path $Runtime 'bin\dsh.cmd'
  $node = Join-Path $Runtime 'node\node.exe'
  if (-not $env:DSH_HOME) { $env:DSH_HOME = Join-Path $env:USERPROFILE '.ds-harness-desktop\dsh-home' }
}
if (-not (Test-Path -LiteralPath $launcher)) { throw "找不到 DSH 启动脚本 $launcher" }
$profileDir = Join-Path $env:DSH_HOME "profiles\$target"
if ($official -and -not (Test-Path -LiteralPath (Join-Path $profileDir 'package.json'))) {
  throw '请先启动一次官方桌面端，完全退出后再安装。'
}
if ($Action -eq 'Install') {
  Write-Host "DSH $target · $profileDir"
  if (-not $Archive) {
    & $launcher plugin --profile $target add 'dsh-plugin-starpost@latest' '--registry=https://registry.npmjs.org'
    exit $LASTEXITCODE
  }
  $vendor = Join-Path $profileDir 'vendor'
  New-Item -ItemType Directory -Force -Path $vendor | Out-Null
  $archiveHash = (Get-FileHash -LiteralPath $Archive -Algorithm SHA256).Hash.Substring(0,16)
  $packageFile = "dsh-plugin-starpost-$archiveHash.tgz"
  Copy-Item -LiteralPath $Archive -Destination (Join-Path $vendor $packageFile) -Force
  & $launcher plugin --profile $target add "file:vendor/$packageFile" '--registry=https://registry.npmjs.org'
} else {
  $cli = Join-Path $profileDir 'node_modules\dsh-plugin-starpost\src\account.mjs'
  if (-not (Test-Path -LiteralPath $cli)) { throw '请先安装插件包' }
  $command = switch ($Action) { 'HubLogin' { 'hub-login' } 'HubComplete' { 'hub-complete' } 'HubCancel' { 'hub-cancel' } default { $Action.ToLowerInvariant() } }
  $flags = @($command)
  if ($Session) { $flags += @('--session',$Session) }
  if ($Mode) { $flags += @('--mode',$Mode) }
  if ($SquareMode) { $flags += @('--square-mode',$SquareMode) }
  if ($FeedMode) { $flags += @('--feed-mode',$FeedMode) }
  if ($DigestIntervalMs) { $flags += @('--digest-interval-ms',[string]$DigestIntervalMs) }
  if ($CredentialFile) { $flags += @('--file',(Resolve-Path -LiteralPath $CredentialFile).Path) }
  & $node $cli @flags
}
exit $LASTEXITCODE
