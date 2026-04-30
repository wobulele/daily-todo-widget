# 每日待办桌面小组件

一个 Windows 桌面待办事项小组件，使用 PowerShell + WPF 实现。它不需要安装第三方依赖，双击批处理文件即可运行，适合放在桌面边缘长期使用。

## 功能特性

- 桌面悬浮待办窗口：无边框、可拖动、可调整大小、可置顶。
- 小猫尾巴迷你模式：点击 `猫猫` 后收起到桌面边缘，只露出小猫尾巴；鼠标移到尾巴上显示小猫，单击小猫恢复待办窗口。
- 每日事项：每天都会显示，完成状态按日期分别保存。
- 当天事项：只在指定日期显示，适合今天、明天或未来某天的安排。
- 日历视图：可以查看过去和未来任意日期的待办，也可以提前给未来日期添加任务。
- 任务操作：双击任务切换完成状态，右键任务可以评论、复制、修改、删除。
- 任务排序：选中任务后点 `置顶` 可以移动到当前分组顶部；同组内也支持拖拽调整顺序。
- 开机自启动：提供安装和卸载脚本，注册到当前用户的 Windows 启动文件夹。
- 本地保存：任务数据保存在本目录的 `todo-data.json`，默认不提交到 GitHub。

## 快速开始

双击运行：

```bat
Start-TodoWidget.bat
```

如果 PowerShell 执行策略阻止运行，也可以在项目目录执行：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\TodoWidget.ps1
```

## 使用说明

### 添加任务

在底部输入框输入任务内容，选择任务类型后点击 `加`。

- `当天`：添加到当前正在查看的日期。
- `明天`：添加到当前查看日期的下一天，并切换到那一天。
- `每日`：每天都显示，完成状态按日期独立记录。
- `选日`：显示日期选择器，可添加到任意日期。

如果粘贴多行文本，每一行会作为一条独立任务添加。

### 完成、修改和删除

- 双击任务行：切换完成 / 未完成。
- 点击任务右侧 `改`：修改任务内容。
- 右键任务：打开菜单，可评论、复制任务内容、修改或删除。
- 评论会以小字显示在任务下面；任务内容过长时会在列表中省略，但完整内容仍可复制或修改。

### 日期和历史记录

点击顶部 `日历` 按钮可以切换日期。过去日期、今天和未来日期都可以查看，也允许继续修改、评论、删除和勾选完成。

### 小猫尾巴模式

点击顶部 `猫猫` 后，主窗口会收起到屏幕边缘，显示为一截小猫尾巴。鼠标移到尾巴上会弹出小猫，单击小猫恢复完整待办窗口。拖动小猫到屏幕边缘会重新吸附成尾巴。

## 开机自启动

安装开机自启动：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Install-Startup.ps1
```

安装脚本会在当前用户启动文件夹创建快捷方式，目标指向：

```text
Start-TodoWidget.bat
```

取消开机自启动：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Uninstall-Startup.ps1
```

## 数据文件

首次启动后会生成 `todo-data.json`。它保存：

- 窗口位置和大小。
- 小猫尾巴位置。
- 每日事项和当天事项。
- 任务评论。
- 每日任务在不同日期的完成状态。

`todo-data.json` 包含个人待办内容，已经在 `.gitignore` 中忽略。仓库只保留 `todo-data.example.json` 作为结构示例。

## 测试

核心逻辑测试：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test-TodoWidget.ps1
```

主窗口烟测：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\TodoWidget.ps1 -SmokeTest
```

小猫迷你模式烟测：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\TodoWidget.ps1 -MiniSmokeTest
```

## 文件说明

- `TodoWidget.ps1`：WPF 桌面小组件主程序。
- `TodoCore.ps1`：任务数据结构、日期逻辑、增删改查和保存加载逻辑。
- `Start-TodoWidget.bat`：双击启动入口。
- `Install-Startup.ps1`：创建 Windows 开机启动快捷方式。
- `Uninstall-Startup.ps1`：删除开机启动快捷方式。
- `Test-TodoWidget.ps1`：核心逻辑测试。
- `todo-data.example.json`：空数据示例。
- `todo-data.json`：本地个人数据文件，默认不提交。

## 注意事项

- 修改脚本后，需要关闭已经运行的小组件并重新启动，WPF 窗口不会自动热更新。
- 如果右键复制时剪贴板被其他程序占用，小组件会重试；失败时只提示错误，不会退出。
- 如果数据文件损坏，程序会自动备份损坏文件并创建新状态。
