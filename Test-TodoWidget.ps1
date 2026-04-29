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
Assert-Equal $state.todayTasks.Count 0 'Cross-day update clears today-only tasks'
Assert-Equal $state.dailyTasks[0].done $false 'Cross-day update resets daily completion'
Assert-Equal $state.dailyTasks[0].completedAt $null 'Cross-day update clears daily completion time'

$state.todayTasks += New-TodoTask -Title 'Call mom' -Kind 'today' -Now $today
$state.dailyTasks[0].done = $true
$state.lastDate = '2026-04-29'
$state = Update-TodoStateForDate -State $state -Now $today
Assert-Equal $state.todayTasks.Count 1 'Same-day update keeps today tasks'
Assert-Equal $state.dailyTasks[0].done $true 'Same-day update keeps completion state'

$taskId = $state.todayTasks[0].id
Set-TodoTaskDone -State $state -TaskId $taskId -Done $true -Now $today | Out-Null
Assert-Equal $state.todayTasks[0].done $true 'Task toggle can mark done'
Assert-True ([string]::IsNullOrWhiteSpace($state.todayTasks[0].completedAt) -eq $false) 'Task toggle records completion time'

Set-TodoTaskDone -State $state -TaskId $taskId -Done $false -Now $today | Out-Null
Assert-Equal $state.todayTasks[0].done $false 'Task toggle can mark undone'
Assert-Equal $state.todayTasks[0].completedAt $null 'Task toggle clears completion time'

$state.window.miniLeft = [double]::NaN
$state.window.miniTop = [double]::PositiveInfinity
$state = Normalize-TodoState -State $state -Now $today
Assert-Equal $state.window.miniLeft $null 'State normalization clears invalid mini left'
Assert-Equal $state.window.miniTop $null 'State normalization clears invalid mini top'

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

Write-Host 'All TodoWidget tests passed.'
