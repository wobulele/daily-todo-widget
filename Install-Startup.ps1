$ErrorActionPreference = 'Stop'

$scriptPath = Join-Path $PSScriptRoot 'TodoWidget.ps1'
if (-not (Test-Path -LiteralPath $scriptPath)) {
    throw "Cannot find $scriptPath"
}

$startupFolder = [Environment]::GetFolderPath('Startup')
$oldShortcutPath = Join-Path $startupFolder 'Daily Todo Widget.lnk'
$shortcutPath = Join-Path $startupFolder '每日待办小组件.lnk'
$powershellPath = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'

$shell = New-Object -ComObject WScript.Shell
$shortcut = $shell.CreateShortcut($shortcutPath)
$shortcut.TargetPath = $powershellPath
$shortcut.Arguments = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$scriptPath`""
$shortcut.WorkingDirectory = $PSScriptRoot
$shortcut.Description = '每日桌面待办小组件'
$shortcut.IconLocation = "$powershellPath,0"
$shortcut.Save()

if (Test-Path -LiteralPath $oldShortcutPath) {
    Remove-Item -LiteralPath $oldShortcutPath -Force
}

Write-Host "开机启动快捷方式已创建："
Write-Host $shortcutPath
