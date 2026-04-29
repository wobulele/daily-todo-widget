# 每日待办小组件

Windows 桌面每日待办小组件，使用 PowerShell WPF 实现，不需要安装第三方依赖。

## 使用

1. 双击 `Start-TodoWidget.bat` 启动。
2. 在底部输入框新增任务。
3. 下拉框选择 `今日` 或 `每日`：
   - `今日`：只保留当天。
   - `每日`：每天第一次打开时自动恢复为未完成。
4. 双击任务行切换完成状态；完成后文字会加横杠并变浅。
5. 单击任务行会选中任务；再点击上方 `置顶`，会把它移动到当前分组最上面。
6. 按住任务行拖到同一分组的另一个任务上，可调整顺序。
7. 拖动窗口四边或四角可以调整大小，内容会自动适配。
8. 点击 `猫猫` 会收起为猫头迷你浮窗；拖动猫头可以移动位置，双击猫头恢复完整窗口。
9. 把猫头拖到屏幕边缘会自动缩成一截尾巴；鼠标移到尾巴上会弹出猫头，再双击猫头恢复完整窗口。

## 开机自动启动

右键 PowerShell，选择普通运行即可：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Install-Startup.ps1
```

取消开机启动：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Uninstall-Startup.ps1
```

## 文件

- `TodoWidget.ps1`：桌面小组件主程序。
- `TodoCore.ps1`：待办数据和每日刷新逻辑。
- `todo-data.json`：首次启动后自动生成，保存任务和窗口位置；包含个人待办内容，默认不上传到 GitHub。
- `todo-data.example.json`：空数据示例。
- `Start-TodoWidget.bat`：双击启动入口。
- `Install-Startup.ps1`：创建 Windows 登录启动快捷方式，名称为 `每日待办小组件.lnk`。
- `Uninstall-Startup.ps1`：删除登录启动快捷方式。
- `Test-TodoWidget.ps1`：核心逻辑测试。
