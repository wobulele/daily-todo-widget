function Get-TodoDateStamp {
    param([datetime]$Now = (Get-Date))
    return $Now.ToString('yyyy-MM-dd')
}

function Get-TodoTimestamp {
    param([datetime]$Now = (Get-Date))
    return $Now.ToString('s')
}

function ConvertTo-TodoDateStamp {
    param(
        [object]$Value,
        [datetime]$Fallback = (Get-Date)
    )

    if ($null -eq $Value -or [string]::IsNullOrWhiteSpace([string]$Value)) {
        return Get-TodoDateStamp -Now $Fallback
    }

    try {
        return ([datetime]$Value).ToString('yyyy-MM-dd')
    }
    catch {
        return Get-TodoDateStamp -Now $Fallback
    }
}

function New-TodoTask {
    param(
        [Parameter(Mandatory = $true)][string]$Title,
        [ValidateSet('daily', 'today')][string]$Kind = 'today',
        [string]$DueDate = $null,
        [datetime]$Now = (Get-Date)
    )

    $cleanTitle = $Title.Trim()
    if ([string]::IsNullOrWhiteSpace($cleanTitle)) {
        throw 'Task title cannot be empty.'
    }

    return [pscustomobject]@{
        id          = [guid]::NewGuid().ToString('N')
        title       = $cleanTitle
        kind        = $Kind
        dueDate     = if ($Kind -eq 'daily') { $null } else { ConvertTo-TodoDateStamp -Value $DueDate -Fallback $Now }
        comment     = ''
        done        = $false
        createdAt   = Get-TodoTimestamp -Now $Now
        completedAt = $null
    }
}

function New-TodoState {
    param([datetime]$Now = (Get-Date))

    return [pscustomobject]@{
        version    = 1
        lastDate   = Get-TodoDateStamp -Now $Now
        window     = [pscustomobject]@{
            left    = $null
            top     = $null
            width   = 320
            height  = 460
            miniLeft = $null
            miniTop  = $null
            topmost = $true
        }
        dailyTasks = @()
        todayTasks = @()
        dailyTaskStatus = @()
    }
}

function ConvertTo-TodoArray {
    param([object]$Value)

    if ($null -eq $Value) {
        return @()
    }

    if ($Value -is [array]) {
        return @($Value)
    }

    return @($Value)
}

function Ensure-TodoProperty {
    param(
        [Parameter(Mandatory = $true)][object]$Object,
        [Parameter(Mandatory = $true)][string]$Name,
        [object]$Value
    )

    if (-not ($Object.PSObject.Properties.Name -contains $Name)) {
        $Object | Add-Member -NotePropertyName $Name -NotePropertyValue $Value
    }
}

function ConvertTo-TodoNumberOrNull {
    param([object]$Value)

    if ($null -eq $Value) {
        return $null
    }

    try {
        $number = [double]$Value
        if ([double]::IsNaN($number) -or [double]::IsInfinity($number)) {
            return $null
        }

        return $number
    }
    catch {
        return $null
    }
}

function Normalize-TodoTask {
    param(
        [Parameter(Mandatory = $true)][object]$Task,
        [ValidateSet('daily', 'today')][string]$Kind,
        [string]$DefaultDueDate = $null,
        [datetime]$Now = (Get-Date)
    )

    Ensure-TodoProperty -Object $Task -Name 'id' -Value ([guid]::NewGuid().ToString('N'))
    Ensure-TodoProperty -Object $Task -Name 'title' -Value ''
    Ensure-TodoProperty -Object $Task -Name 'kind' -Value $Kind
    Ensure-TodoProperty -Object $Task -Name 'dueDate' -Value $DefaultDueDate
    Ensure-TodoProperty -Object $Task -Name 'comment' -Value ''
    Ensure-TodoProperty -Object $Task -Name 'done' -Value $false
    Ensure-TodoProperty -Object $Task -Name 'createdAt' -Value (Get-TodoTimestamp -Now $Now)
    Ensure-TodoProperty -Object $Task -Name 'completedAt' -Value $null

    if ([string]::IsNullOrWhiteSpace([string]$Task.id)) {
        $Task.id = [guid]::NewGuid().ToString('N')
    }

    $Task.title = ([string]$Task.title).Trim()
    $Task.comment = ([string]$Task.comment).Trim()
    $Task.kind = $Kind
    $Task.done = [bool]$Task.done
    if ($Kind -eq 'daily') {
        $Task.dueDate = $null
    }
    else {
        $Task.dueDate = ConvertTo-TodoDateStamp -Value $Task.dueDate -Fallback $Now
    }

    return $Task
}

function Normalize-DailyTaskStatus {
    param(
        [Parameter(Mandatory = $true)][object]$Status,
        [datetime]$Now = (Get-Date)
    )

    Ensure-TodoProperty -Object $Status -Name 'taskId' -Value ''
    Ensure-TodoProperty -Object $Status -Name 'date' -Value (Get-TodoDateStamp -Now $Now)
    Ensure-TodoProperty -Object $Status -Name 'done' -Value $false
    Ensure-TodoProperty -Object $Status -Name 'completedAt' -Value $null

    $Status.taskId = ([string]$Status.taskId).Trim()
    $Status.date = ConvertTo-TodoDateStamp -Value $Status.date -Fallback $Now
    $Status.done = [bool]$Status.done

    return $Status
}

function Normalize-TodoState {
    param(
        [object]$State,
        [datetime]$Now = (Get-Date)
    )

    if ($null -eq $State) {
        return New-TodoState -Now $Now
    }

    Ensure-TodoProperty -Object $State -Name 'version' -Value 2
    Ensure-TodoProperty -Object $State -Name 'lastDate' -Value (Get-TodoDateStamp -Now $Now)
    $State.lastDate = ConvertTo-TodoDateStamp -Value $State.lastDate -Fallback $Now
    Ensure-TodoProperty -Object $State -Name 'window' -Value $null
    if ($null -eq $State.window) {
        $State.window = (New-TodoState -Now $Now).window
    }

    Ensure-TodoProperty -Object $State.window -Name 'left' -Value $null
    Ensure-TodoProperty -Object $State.window -Name 'top' -Value $null
    Ensure-TodoProperty -Object $State.window -Name 'width' -Value 320
    Ensure-TodoProperty -Object $State.window -Name 'height' -Value 460
    Ensure-TodoProperty -Object $State.window -Name 'miniLeft' -Value $null
    Ensure-TodoProperty -Object $State.window -Name 'miniTop' -Value $null
    Ensure-TodoProperty -Object $State.window -Name 'topmost' -Value $true

    $State.window.left = ConvertTo-TodoNumberOrNull -Value $State.window.left
    $State.window.top = ConvertTo-TodoNumberOrNull -Value $State.window.top
    $State.window.width = ConvertTo-TodoNumberOrNull -Value $State.window.width
    $State.window.height = ConvertTo-TodoNumberOrNull -Value $State.window.height
    $State.window.miniLeft = ConvertTo-TodoNumberOrNull -Value $State.window.miniLeft
    $State.window.miniTop = ConvertTo-TodoNumberOrNull -Value $State.window.miniTop

    if ($null -eq $State.window.width) {
        $State.window.width = 320
    }

    if ($null -eq $State.window.height) {
        $State.window.height = 460
    }

    Ensure-TodoProperty -Object $State -Name 'dailyTasks' -Value @()
    Ensure-TodoProperty -Object $State -Name 'todayTasks' -Value @()
    Ensure-TodoProperty -Object $State -Name 'dailyTaskStatus' -Value @()

    $State.dailyTasks = @(ConvertTo-TodoArray -Value $State.dailyTasks | ForEach-Object {
        Normalize-TodoTask -Task $_ -Kind 'daily' -Now $Now
    } | Where-Object { -not [string]::IsNullOrWhiteSpace($_.title) })

    $defaultDueDate = $State.lastDate
    $State.todayTasks = @(ConvertTo-TodoArray -Value $State.todayTasks | ForEach-Object {
        Normalize-TodoTask -Task $_ -Kind 'today' -DefaultDueDate $defaultDueDate -Now $Now
    } | Where-Object { -not [string]::IsNullOrWhiteSpace($_.title) })

    $State.dailyTaskStatus = @(ConvertTo-TodoArray -Value $State.dailyTaskStatus | ForEach-Object {
        Normalize-DailyTaskStatus -Status $_ -Now $Now
    } | Where-Object { -not [string]::IsNullOrWhiteSpace($_.taskId) })

    foreach ($task in @($State.dailyTasks | Where-Object { $_.done })) {
        $status = Find-DailyTaskStatus -State $State -TaskId $task.id -Date $State.lastDate -Create
        $status.done = $true
        $status.completedAt = $task.completedAt
    }

    return $State
}

function Update-TodoStateForDate {
    param(
        [object]$State,
        [datetime]$Now = (Get-Date)
    )

    $State = Normalize-TodoState -State $State -Now $Now
    $today = Get-TodoDateStamp -Now $Now

    $State.lastDate = $today

    return $State
}

function Add-TodoTask {
    param(
        [Parameter(Mandatory = $true)][object]$State,
        [Parameter(Mandatory = $true)][string]$Title,
        [ValidateSet('daily', 'today')][string]$Kind = 'today',
        [string]$DueDate = $null,
        [datetime]$Now = (Get-Date)
    )

    $task = New-TodoTask -Title $Title -Kind $Kind -DueDate $DueDate -Now $Now

    if ($Kind -eq 'daily') {
        $State.dailyTasks = @($State.dailyTasks) + $task
    }
    else {
        $State.todayTasks = @($State.todayTasks) + $task
    }

    return $task
}

function Find-TodoTask {
    param(
        [Parameter(Mandatory = $true)][object]$State,
        [Parameter(Mandatory = $true)][string]$TaskId
    )

    foreach ($task in @($State.dailyTasks) + @($State.todayTasks)) {
        if ($task.id -eq $TaskId) {
            return $task
        }
    }

    return $null
}

function Find-DailyTaskStatus {
    param(
        [Parameter(Mandatory = $true)][object]$State,
        [Parameter(Mandatory = $true)][string]$TaskId,
        [Parameter(Mandatory = $true)][string]$Date,
        [switch]$Create
    )

    $dateStamp = ConvertTo-TodoDateStamp -Value $Date
    foreach ($status in @($State.dailyTaskStatus)) {
        if ($status.taskId -eq $TaskId -and $status.date -eq $dateStamp) {
            return $status
        }
    }

    if (-not $Create) {
        return $null
    }

    $status = [pscustomobject]@{
        taskId      = $TaskId
        date        = $dateStamp
        done        = $false
        completedAt = $null
    }
    $State.dailyTaskStatus = @($State.dailyTaskStatus) + $status
    return $status
}

function Get-TodoTasksForDate {
    param(
        [Parameter(Mandatory = $true)][object]$State,
        [Parameter(Mandatory = $true)][string]$Date
    )

    $dateStamp = ConvertTo-TodoDateStamp -Value $Date
    return @($State.todayTasks | Where-Object { (ConvertTo-TodoDateStamp -Value $_.dueDate) -eq $dateStamp })
}

function Get-TodoTaskDoneForDate {
    param(
        [Parameter(Mandatory = $true)][object]$State,
        [Parameter(Mandatory = $true)][string]$TaskId,
        [Parameter(Mandatory = $true)][string]$Date
    )

    $dailyTask = @($State.dailyTasks | Where-Object { $_.id -eq $TaskId } | Select-Object -First 1)
    if ($dailyTask.Count -gt 0) {
        $status = Find-DailyTaskStatus -State $State -TaskId $TaskId -Date $Date
        return ($null -ne $status -and [bool]$status.done)
    }

    $task = Find-TodoTask -State $State -TaskId $TaskId
    if ($null -eq $task) {
        return $false
    }

    return [bool]$task.done
}

function Set-TodoTaskDone {
    param(
        [Parameter(Mandatory = $true)][object]$State,
        [Parameter(Mandatory = $true)][string]$TaskId,
        [Parameter(Mandatory = $true)][bool]$Done,
        [string]$Date = $null,
        [datetime]$Now = (Get-Date)
    )

    $dateStamp = if ([string]::IsNullOrWhiteSpace($Date)) { Get-TodoDateStamp -Now $Now } else { ConvertTo-TodoDateStamp -Value $Date -Fallback $Now }
    $dailyTask = @($State.dailyTasks | Where-Object { $_.id -eq $TaskId } | Select-Object -First 1)
    if ($dailyTask.Count -gt 0) {
        $task = $dailyTask[0]
        $status = Find-DailyTaskStatus -State $State -TaskId $TaskId -Date $dateStamp -Create
        $status.done = $Done
        $status.completedAt = if ($Done) { Get-TodoTimestamp -Now $Now } else { $null }
        $task.done = $Done
        $task.completedAt = $status.completedAt
        return $true
    }

    $task = Find-TodoTask -State $State -TaskId $TaskId
    if ($null -eq $task) {
        return $false
    }

    $task.done = $Done
    $task.completedAt = if ($Done) { Get-TodoTimestamp -Now $Now } else { $null }
    return $true
}

function Set-TodoTaskTitle {
    param(
        [Parameter(Mandatory = $true)][object]$State,
        [Parameter(Mandatory = $true)][string]$TaskId,
        [Parameter(Mandatory = $true)][string]$Title
    )

    $task = Find-TodoTask -State $State -TaskId $TaskId
    if ($null -eq $task) {
        return $false
    }

    $cleanTitle = $Title.Trim()
    if ([string]::IsNullOrWhiteSpace($cleanTitle)) {
        return $false
    }

    $task.title = $cleanTitle
    return $true
}

function Set-TodoTaskComment {
    param(
        [Parameter(Mandatory = $true)][object]$State,
        [Parameter(Mandatory = $true)][string]$TaskId,
        [string]$Comment = ''
    )

    $task = Find-TodoTask -State $State -TaskId $TaskId
    if ($null -eq $task) {
        return $false
    }

    $task.comment = ([string]$Comment).Trim()
    return $true
}

function Remove-TodoTask {
    param(
        [Parameter(Mandatory = $true)][object]$State,
        [Parameter(Mandatory = $true)][string]$TaskId
    )

    $beforeCount = @($State.dailyTasks).Count + @($State.todayTasks).Count
    $State.dailyTasks = @($State.dailyTasks | Where-Object { $_.id -ne $TaskId })
    $State.todayTasks = @($State.todayTasks | Where-Object { $_.id -ne $TaskId })
    $afterCount = @($State.dailyTasks).Count + @($State.todayTasks).Count

    return ($beforeCount -ne $afterCount)
}

function Move-TodoTaskToTop {
    param(
        [Parameter(Mandatory = $true)][object]$State,
        [Parameter(Mandatory = $true)][string]$TaskId
    )

    $dailyTask = @($State.dailyTasks | Where-Object { $_.id -eq $TaskId } | Select-Object -First 1)
    if ($dailyTask.Count -gt 0) {
        $task = $dailyTask[0]
        $State.dailyTasks = @($task) + @($State.dailyTasks | Where-Object { $_.id -ne $TaskId })
        return $true
    }

    $todayTask = @($State.todayTasks | Where-Object { $_.id -eq $TaskId } | Select-Object -First 1)
    if ($todayTask.Count -gt 0) {
        $task = $todayTask[0]
        $State.todayTasks = @($task) + @($State.todayTasks | Where-Object { $_.id -ne $TaskId })
        return $true
    }

    return $false
}

function Move-TodoTaskBefore {
    param(
        [Parameter(Mandatory = $true)][object]$State,
        [Parameter(Mandatory = $true)][string]$TaskId,
        [Parameter(Mandatory = $true)][string]$BeforeTaskId
    )

    if ($TaskId -eq $BeforeTaskId) {
        return $false
    }

    $dailyTask = @($State.dailyTasks | Where-Object { $_.id -eq $TaskId } | Select-Object -First 1)
    $dailyBeforeTask = @($State.dailyTasks | Where-Object { $_.id -eq $BeforeTaskId } | Select-Object -First 1)
    if ($dailyTask.Count -gt 0 -and $dailyBeforeTask.Count -gt 0) {
        $task = $dailyTask[0]
        $newTasks = @()
        foreach ($item in @($State.dailyTasks | Where-Object { $_.id -ne $TaskId })) {
            if ($item.id -eq $BeforeTaskId) {
                $newTasks += $task
            }
            $newTasks += $item
        }
        $State.dailyTasks = @($newTasks)
        return $true
    }

    $todayTask = @($State.todayTasks | Where-Object { $_.id -eq $TaskId } | Select-Object -First 1)
    $todayBeforeTask = @($State.todayTasks | Where-Object { $_.id -eq $BeforeTaskId } | Select-Object -First 1)
    if ($todayTask.Count -gt 0 -and $todayBeforeTask.Count -gt 0) {
        $task = $todayTask[0]
        $newTasks = @()
        foreach ($item in @($State.todayTasks | Where-Object { $_.id -ne $TaskId })) {
            if ($item.id -eq $BeforeTaskId) {
                $newTasks += $task
            }
            $newTasks += $item
        }
        $State.todayTasks = @($newTasks)
        return $true
    }

    return $false
}

function Load-TodoState {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [datetime]$Now = (Get-Date)
    )

    if (-not (Test-Path -LiteralPath $Path)) {
        return New-TodoState -Now $Now
    }

    try {
        $json = Get-Content -LiteralPath $Path -Raw -Encoding UTF8
        if ([string]::IsNullOrWhiteSpace($json)) {
            return New-TodoState -Now $Now
        }

        $state = $json | ConvertFrom-Json
        return Update-TodoStateForDate -State $state -Now $Now
    }
    catch {
        $backupPath = "$Path.broken-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
        Copy-Item -LiteralPath $Path -Destination $backupPath -Force
        return New-TodoState -Now $Now
    }
}

function Save-TodoState {
    param(
        [Parameter(Mandatory = $true)][object]$State,
        [Parameter(Mandatory = $true)][string]$Path
    )

    $parent = Split-Path -Parent $Path
    if (-not [string]::IsNullOrWhiteSpace($parent) -and -not (Test-Path -LiteralPath $parent)) {
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
    }

    $json = $State | ConvertTo-Json -Depth 10
    $encoding = [System.Text.UTF8Encoding]::new($false)
    $lastError = $null

    for ($attempt = 1; $attempt -le 8; $attempt++) {
        try {
            [System.IO.File]::WriteAllText($Path, $json, $encoding)
            return
        }
        catch [System.IO.IOException] {
            $lastError = $_
            Start-Sleep -Milliseconds (60 * $attempt)
        }
    }

    throw $lastError
}
