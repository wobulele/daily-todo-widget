$ErrorActionPreference = 'Stop'

. "$PSScriptRoot\TodoCore.ps1"

function Assert-Equal {
    param(
        [object]$Actual,
        [object]$Expected,
        [string]$Message
    )

    if ($Actual -ne $Expected) {
        throw "$Message. Expected: '$Expected'; Actual: '$Actual'"
    }
}

function Assert-True {
    param(
        [bool]$Condition,
        [string]$Message
    )

    if (-not $Condition) {
        throw $Message
    }
}

$today = [datetime]'2026-04-29'
$yesterday = [datetime]'2026-04-28'

$state = New-TodoState -Now $today
Assert-Equal $state.lastDate '2026-04-29' 'New state stores current date'
Assert-Equal $state.dailyTasks.Count 0 'New state starts with no daily tasks'
Assert-Equal $state.todayTasks.Count 0 'New state starts with no today tasks'

$state.dailyTasks += New-TodoTask -Title 'Drink water' -Kind 'daily' -Now $yesterday
$state.todayTasks += New-TodoTask -Title 'Buy flowers' -Kind 'today' -Now $yesterday
$state.dailyTasks[0].done = $true
$state.dailyTasks[0].completedAt = '2026-04-28T09:00:00'
$state.todayTasks[0].done = $true
$state.lastDate = '2026-04-28'

$state = Update-TodoStateForDate -State $state -Now $today
Assert-Equal $state.lastDate '2026-04-29' 'Cross-day update stores new date'
Assert-Equal $state.dailyTasks.Count 1 'Cross-day update keeps daily tasks'
Assert-Equal $state.todayTasks.Count 1 'Cross-day update keeps dated tasks for history'
Assert-Equal @(Get-TodoTasksForDate -State $state -Date '2026-04-28').Count 1 'Yesterday task remains visible in yesterday view'
Assert-Equal @(Get-TodoTasksForDate -State $state -Date '2026-04-29').Count 0 'Yesterday task does not appear in today view'
Assert-Equal (Get-TodoTaskDoneForDate -State $state -TaskId $state.dailyTasks[0].id -Date '2026-04-29') $false 'Daily completion starts clear for the new day'

$state.todayTasks += New-TodoTask -Title 'Call mom' -Kind 'today' -Now $today
$state.dailyTasks[0].done = $true
$state.lastDate = '2026-04-29'
$state = Update-TodoStateForDate -State $state -Now $today
Assert-Equal @(Get-TodoTasksForDate -State $state -Date '2026-04-29').Count 1 'Same-day update keeps today tasks'
Assert-Equal $state.dailyTasks[0].done $true 'Same-day update keeps completion state'

$taskId = (Get-TodoTasksForDate -State $state -Date '2026-04-29')[0].id
Set-TodoTaskDone -State $state -TaskId $taskId -Done $true -Now $today | Out-Null
$currentTask = (Get-TodoTasksForDate -State $state -Date '2026-04-29')[0]
Assert-Equal $currentTask.done $true 'Task toggle can mark done'
Assert-True ([string]::IsNullOrWhiteSpace($currentTask.completedAt) -eq $false) 'Task toggle records completion time'

Set-TodoTaskDone -State $state -TaskId $taskId -Done $false -Now $today | Out-Null
$currentTask = (Get-TodoTasksForDate -State $state -Date '2026-04-29')[0]
Assert-Equal $currentTask.done $false 'Task toggle can mark undone'
Assert-Equal $currentTask.completedAt $null 'Task toggle clears completion time'

$state.window.miniLeft = [double]::NaN
$state.window.miniTop = [double]::PositiveInfinity
$state = Normalize-TodoState -State $state -Now $today
Assert-Equal $state.window.miniLeft $null 'State normalization clears invalid mini left'
Assert-Equal $state.window.miniTop $null 'State normalization clears invalid mini top'

$state = New-TodoState -Now $today
$legacyDaily = Add-TodoTask -State $state -Title 'Legacy daily' -Kind 'daily' -Now $today
$legacyDaily.done = $true
$legacyDaily.completedAt = '2026-04-29T08:00:00'
$state = Normalize-TodoState -State $state -Now $today
Assert-Equal (Get-TodoTaskDoneForDate -State $state -TaskId $legacyDaily.id -Date '2026-04-29') $true 'Normalization migrates legacy daily completion into date status'

$state = New-TodoState -Now $today
$todayTask = Add-TodoTask -State $state -Title 'Today only' -Kind 'today' -DueDate '2026-04-29' -Now $today
$todaySecondTask = Add-TodoTask -State $state -Title 'Second today only' -Kind 'today' -DueDate '2026-04-29' -Now $today
$tomorrowTask = Add-TodoTask -State $state -Title 'Tomorrow only' -Kind 'today' -DueDate '2026-04-30' -Now $today
$todayDatedTasks = @(Get-TodoTasksForDate -State $state -Date '2026-04-29')
Assert-Equal $todayDatedTasks.Count 2 'Date filter returns each today task as a separate item'
Assert-Equal $todayDatedTasks[0].id $todayTask.id 'Date filter keeps first today task separate'
Assert-Equal $todayDatedTasks[1].id $todaySecondTask.id 'Date filter keeps second today task separate'
Assert-Equal @(Get-TodoTasksForDate -State $state -Date '2026-04-30').Count 1 'Date filter returns tomorrow task'
Assert-Equal (Get-TodoTasksForDate -State $state -Date '2026-04-30')[0].id $tomorrowTask.id 'Tomorrow view contains the scheduled task'

Set-TodoTaskDone -State $state -TaskId $tomorrowTask.id -Done $true -Now ([datetime]'2026-04-30') | Out-Null
Assert-Equal $tomorrowTask.done $true 'Future dated task can be completed on its date'

Set-TodoTaskTitle -State $state -TaskId $tomorrowTask.id -Title 'Tomorrow edited' | Out-Null
Set-TodoTaskComment -State $state -TaskId $tomorrowTask.id -Comment 'Bring notebook' | Out-Null
Assert-Equal $tomorrowTask.title 'Tomorrow edited' 'Task title can be edited'
Assert-Equal $tomorrowTask.comment 'Bring notebook' 'Task comment can be edited'

$dailyTask = Add-TodoTask -State $state -Title 'Daily review' -Kind 'daily' -Now $today
Set-TodoTaskDone -State $state -TaskId $dailyTask.id -Done $true -Date '2026-04-29' -Now $today | Out-Null
Assert-Equal (Get-TodoTaskDoneForDate -State $state -TaskId $dailyTask.id -Date '2026-04-29') $true 'Daily task can be completed for one date'
Assert-Equal (Get-TodoTaskDoneForDate -State $state -TaskId $dailyTask.id -Date '2026-04-30') $false 'Daily completion does not leak to another date'

$state = New-TodoState -Now $today
$firstToday = Add-TodoTask -State $state -Title 'First today' -Kind 'today' -Now $today
$secondToday = Add-TodoTask -State $state -Title 'Second today' -Kind 'today' -Now $today
$firstDaily = Add-TodoTask -State $state -Title 'First daily' -Kind 'daily' -Now $today
$secondDaily = Add-TodoTask -State $state -Title 'Second daily' -Kind 'daily' -Now $today

Move-TodoTaskToTop -State $state -TaskId $secondToday.id | Out-Null
Assert-Equal $state.todayTasks[0].id $secondToday.id 'Move to top reorders today tasks'
Assert-Equal $state.dailyTasks[0].id $firstDaily.id 'Moving a today task does not reorder daily tasks'

Move-TodoTaskToTop -State $state -TaskId $secondDaily.id | Out-Null
Assert-Equal $state.dailyTasks[0].id $secondDaily.id 'Move to top reorders daily tasks'
Assert-Equal $state.todayTasks[0].id $secondToday.id 'Moving a daily task does not reorder today tasks'

$state = New-TodoState -Now $today
$todayA = Add-TodoTask -State $state -Title 'Today A' -Kind 'today' -Now $today
$todayB = Add-TodoTask -State $state -Title 'Today B' -Kind 'today' -Now $today
$todayC = Add-TodoTask -State $state -Title 'Today C' -Kind 'today' -Now $today
$dailyA = Add-TodoTask -State $state -Title 'Daily A' -Kind 'daily' -Now $today
$dailyB = Add-TodoTask -State $state -Title 'Daily B' -Kind 'daily' -Now $today

Move-TodoTaskBefore -State $state -TaskId $todayC.id -BeforeTaskId $todayA.id | Out-Null
Assert-Equal $state.todayTasks[0].id $todayC.id 'Move before reorders today tasks'
Assert-Equal $state.todayTasks[1].id $todayA.id 'Move before keeps target after moved today task'

Move-TodoTaskBefore -State $state -TaskId $dailyB.id -BeforeTaskId $dailyA.id | Out-Null
Assert-Equal $state.dailyTasks[0].id $dailyB.id 'Move before reorders daily tasks'

$crossGroupMoved = Move-TodoTaskBefore -State $state -TaskId $dailyB.id -BeforeTaskId $todayB.id
Assert-Equal $crossGroupMoved $false 'Move before rejects cross-group moves'
Assert-Equal $state.dailyTasks[0].id $dailyB.id 'Rejected cross-group move keeps daily order'

$state = New-TodoState -Now $today
$deleteTodayA = Add-TodoTask -State $state -Title 'Delete today A' -Kind 'today' -Now $today
$deleteTodayB = Add-TodoTask -State $state -Title 'Delete today B' -Kind 'today' -Now $today
$deleteDaily = Add-TodoTask -State $state -Title 'Keep daily' -Kind 'daily' -Now $today
Remove-TodoTask -State $state -TaskId $deleteTodayA.id | Out-Null
Assert-Equal @($state.todayTasks).Count 1 'Delete removes only the selected today task'
Assert-Equal $state.todayTasks[0].id $deleteTodayB.id 'Delete keeps the other today task'
Assert-Equal @($state.dailyTasks).Count 1 'Delete today does not remove daily tasks'
Assert-Equal $state.dailyTasks[0].id $deleteDaily.id 'Delete keeps daily task'

Write-Host 'All TodoWidget tests passed.'
