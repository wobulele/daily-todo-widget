$ErrorActionPreference = 'Stop'

$startupFolder = [Environment]::GetFolderPath('Startup')
$shortcutPath = Join-Path $startupFolder '每日待办小组件.lnk'
$oldShortcutPath = Join-Path $startupFolder 'Daily Todo Widget.lnk'

if (Test-Path -LiteralPath $shortcutPath) {
    Remove-Item -LiteralPath $shortcutPath -Force
    Write-Host "开机启动快捷方式已删除："
    Write-Host $shortcutPath
}
else {
    Write-Host "未找到开机启动快捷方式："
    Write-Host $shortcutPath
}

if (Test-Path -LiteralPath $oldShortcutPath) {
    Remove-Item -LiteralPath $oldShortcutPath -Force
    Write-Host "旧开机启动快捷方式已删除："
    Write-Host $oldShortcutPath
}
