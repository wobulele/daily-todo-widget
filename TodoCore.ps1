function Get-TodoDateStamp {
    param([datetime]$Now = (Get-Date))
    return $Now.ToString('yyyy-MM-dd')
}

function Get-TodoTimestamp {
    param([datetime]$Now = (Get-Date))
    return $Now.ToString('s')
}

function New-TodoTask {
    param(
        [Parameter(Mandatory = $true)][string]$Title,
        [ValidateSet('daily', 'today')][string]$Kind = 'today',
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
        [datetime]$Now = (Get-Date)
    )

    Ensure-TodoProperty -Object $Task -Name 'id' -Value ([guid]::NewGuid().ToString('N'))
    Ensure-TodoProperty -Object $Task -Name 'title' -Value ''
    Ensure-TodoProperty -Object $Task -Name 'kind' -Value $Kind
    Ensure-TodoProperty -Object $Task -Name 'done' -Value $false
    Ensure-TodoProperty -Object $Task -Name 'createdAt' -Value (Get-TodoTimestamp -Now $Now)
    Ensure-TodoProperty -Object $Task -Name 'completedAt' -Value $null

    if ([string]::IsNullOrWhiteSpace([string]$Task.id)) {
        $Task.id = [guid]::NewGuid().ToString('N')
    }

    $Task.title = ([string]$Task.title).Trim()
    $Task.kind = $Kind
    $Task.done = [bool]$Task.done

    return $Task
}

function Normalize-TodoState {
    param(
        [object]$State,
        [datetime]$Now = (Get-Date)
    )

    if ($null -eq $State) {
        return New-TodoState -Now $Now
    }

    Ensure-TodoProperty -Object $State -Name 'version' -Value 1
    Ensure-TodoProperty -Object $State -Name 'lastDate' -Value (Get-TodoDateStamp -Now $Now)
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

    $State.dailyTasks = @(ConvertTo-TodoArray -Value $State.dailyTasks | ForEach-Object {
        Normalize-TodoTask -Task $_ -Kind 'daily' -Now $Now
    } | Where-Object { -not [string]::IsNullOrWhiteSpace($_.title) })

    $State.todayTasks = @(ConvertTo-TodoArray -Value $State.todayTasks | ForEach-Object {
        Normalize-TodoTask -Task $_ -Kind 'today' -Now $Now
    } | Where-Object { -not [string]::IsNullOrWhiteSpace($_.title) })

    return $State
}

function Update-TodoStateForDate {
    param(
        [object]$State,
        [datetime]$Now = (Get-Date)
    )

    $State = Normalize-TodoState -State $State -Now $Now
    $today = Get-TodoDateStamp -Now $Now

    if ($State.lastDate -ne $today) {
        foreach ($task in $State.dailyTasks) {
            $task.done = $false
            $task.completedAt = $null
        }

        $State.todayTasks = @()
        $State.lastDate = $today
    }

    return $State
}

function Add-TodoTask {
    param(
        [Parameter(Mandatory = $true)][object]$State,
        [Parameter(Mandatory = $true)][string]$Title,
        [ValidateSet('daily', 'today')][string]$Kind = 'today',
        [datetime]$Now = (Get-Date)
    )

    $task = New-TodoTask -Title $Title -Kind $Kind -Now $Now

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

function Set-TodoTaskDone {
    param(
        [Parameter(Mandatory = $true)][object]$State,
        [Parameter(Mandatory = $true)][string]$TaskId,
        [Parameter(Mandatory = $true)][bool]$Done,
        [datetime]$Now = (Get-Date)
    )

    $task = Find-TodoTask -State $State -TaskId $TaskId
    if ($null -eq $task) {
        return $false
    }

    $task.done = $Done
    $task.completedAt = if ($Done) { Get-TodoTimestamp -Now $Now } else { $null }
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
