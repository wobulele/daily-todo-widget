param(
    [switch]$SmokeTest,
    [switch]$MiniSmokeTest
)

$ErrorActionPreference = 'Stop'

Add-Type -AssemblyName PresentationCore, PresentationFramework, WindowsBase
Add-Type @'
using System;
using System.Runtime.InteropServices;

public static class NativeWindowTools {
    public static readonly IntPtr HWND_TOPMOST = new IntPtr(-1);
    public static readonly IntPtr HWND_NOTOPMOST = new IntPtr(-2);
    public const UInt32 SWP_NOSIZE = 0x0001;
    public const UInt32 SWP_NOMOVE = 0x0002;
    public const UInt32 SWP_NOACTIVATE = 0x0010;
    public const UInt32 SWP_SHOWWINDOW = 0x0040;

    [DllImport("user32.dll", SetLastError = true)]
    public static extern bool SetWindowPos(
        IntPtr hWnd,
        IntPtr hWndInsertAfter,
        int X,
        int Y,
        int cx,
        int cy,
        UInt32 uFlags
    );
}
'@

. "$PSScriptRoot\TodoCore.ps1"

$script:DataPath = Join-Path $PSScriptRoot 'todo-data.json'
$script:State = Load-TodoState -Path $script:DataPath
$script:MiniCatSize = 62
$script:MiniTailShort = 18
$script:MiniTailLong = 48
$script:MiniSnapDistance = 80
$script:MiniMode = 'cat'
$script:MiniEdge = 'right'
$script:SuppressMiniSnap = $false
$script:MiniExpandedFromTail = $false
$script:SelectedTaskId = $null
$script:DragStartPoint = $null
$script:DragTaskId = $null
$script:IsDraggingTask = $false

$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="每日待办"
        Width="320"
        Height="460"
        MinWidth="290"
        MinHeight="380"
        ResizeMode="CanResizeWithGrip"
        WindowStyle="None"
        AllowsTransparency="True"
        Background="Transparent"
        Topmost="True"
        ShowInTaskbar="False"
        FontFamily="Microsoft YaHei UI">
    <Border Background="#E8FBF7F4"
            BorderBrush="#E9DDD8"
            BorderThickness="1"
            CornerRadius="24"
            Padding="14">
        <Border.Effect>
            <DropShadowEffect BlurRadius="22" ShadowDepth="3" Opacity="0.12" Color="#8A6B63"/>
        </Border.Effect>

        <Grid>
            <Grid.RowDefinitions>
                <RowDefinition Height="Auto"/>
                <RowDefinition Height="Auto"/>
                <RowDefinition Height="*"/>
                <RowDefinition Height="Auto"/>
            </Grid.RowDefinitions>

            <Grid x:Name="HeaderBar" Grid.Row="0" Margin="0,0,0,10" Cursor="SizeAll">
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>

                <StackPanel>
                    <TextBlock Text="今日待办"
                               Foreground="#2F2A28"
                               FontSize="24"
                               FontWeight="SemiBold"/>
                    <TextBlock x:Name="DateText"
                               Foreground="#9B8C87"
                               FontSize="12"
                               Margin="2,2,0,0"/>
                </StackPanel>

                <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Top">
                    <Button x:Name="TopmostButton" Content="置顶" Width="44" Height="26" Margin="0,0,5,0"/>
                    <Button x:Name="MinimizeButton" Content="猫猫" Width="38" Height="26" Margin="0,0,5,0"/>
                    <Button x:Name="CloseButton" Content="关" Width="30" Height="26"/>
                </StackPanel>
            </Grid>

            <Border Grid.Row="1"
                    Background="#DAFFF3EF"
                    BorderBrush="#F0D9D0"
                    BorderThickness="1"
                    CornerRadius="16"
                    Padding="10"
                    Margin="0,0,0,10">
                <Grid>
                    <Grid.ColumnDefinitions>
                        <ColumnDefinition Width="*"/>
                        <ColumnDefinition Width="*"/>
                    </Grid.ColumnDefinitions>

                    <StackPanel>
                        <TextBlock Text="每日" Foreground="#A88C84" FontSize="11"/>
                        <TextBlock x:Name="DailyCountText" Foreground="#3B3330" FontSize="16" FontWeight="SemiBold"/>
                    </StackPanel>

                    <StackPanel Grid.Column="1">
                        <TextBlock Text="今日" Foreground="#A88C84" FontSize="11"/>
                        <TextBlock x:Name="TodayCountText" Foreground="#3B3330" FontSize="16" FontWeight="SemiBold"/>
                    </StackPanel>
                </Grid>
            </Border>

            <ScrollViewer Grid.Row="2"
                          VerticalScrollBarVisibility="Auto"
                          HorizontalScrollBarVisibility="Disabled"
                          Padding="0,0,6,0">
                <StackPanel>
                    <TextBlock Text="每日事项" Foreground="#B09F99" FontSize="11" FontWeight="SemiBold" Margin="2,0,0,6"/>
                    <StackPanel x:Name="DailyList"/>
                    <TextBlock Text="今日事项" Foreground="#B09F99" FontSize="11" FontWeight="SemiBold" Margin="2,10,0,6"/>
                    <StackPanel x:Name="TodayList"/>
                    <TextBlock x:Name="EmptyText"
                               Text="先添加一件小事"
                               Foreground="#B8ABA6"
                               FontSize="12"
                               HorizontalAlignment="Center"
                               Margin="0,34,0,0"
                               Visibility="Collapsed"/>
                </StackPanel>
            </ScrollViewer>

            <Border Grid.Row="3"
                    Background="#E6FFFFFF"
                    BorderBrush="#EADDD8"
                    BorderThickness="1"
                    CornerRadius="18"
                    Padding="8"
                    Margin="0,10,0,0">
                <Grid>
                    <Grid.ColumnDefinitions>
                        <ColumnDefinition Width="*"/>
                        <ColumnDefinition Width="82"/>
                        <ColumnDefinition Width="38"/>
                    </Grid.ColumnDefinitions>

                    <TextBox x:Name="TaskInput"
                             BorderThickness="0"
                             Background="Transparent"
                             Foreground="#3B3330"
                             FontSize="13"
                             Padding="4,6"
                             VerticalContentAlignment="Center"/>

                    <ComboBox x:Name="KindPicker"
                              Grid.Column="1"
                              SelectedIndex="0"
                              BorderThickness="0"
                              Background="#E8FFF6F2"
                              Foreground="#6F625E"
                              Margin="6,0">
                        <ComboBoxItem Content="今日" Tag="today"/>
                        <ComboBoxItem Content="每日" Tag="daily"/>
                    </ComboBox>

                    <Button x:Name="AddButton"
                            Grid.Column="2"
                            Content="加"
                            FontSize="14"
                            FontWeight="SemiBold"/>
                </Grid>
            </Border>
        </Grid>
    </Border>
</Window>
'@

$miniXaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="待办猫猫"
        Width="62"
        Height="62"
        ResizeMode="NoResize"
        WindowStyle="None"
        AllowsTransparency="True"
        Background="Transparent"
        Topmost="True"
        ShowInTaskbar="False"
        FontFamily="Microsoft YaHei UI">
    <Grid x:Name="MiniRoot" Cursor="Hand">
        <Border x:Name="CatFace"
                Background="#EFFFF8F2"
                BorderBrush="#E5D0C7"
                BorderThickness="1"
                CornerRadius="24"
                Padding="3">
            <Border.Effect>
                <DropShadowEffect BlurRadius="16" ShadowDepth="2" Opacity="0.13" Color="#8A6B63"/>
            </Border.Effect>
            <Viewbox Stretch="Uniform">
                <Canvas Width="64" Height="64">
                    <Path Fill="#FFF6E6" Stroke="#CDB3A8" StrokeThickness="2.2"
                          Data="M8,31 C8,22 10,14 14,9 C19,11 24,16 28,21 C31,20 33,20 36,20 C40,16 45,11 50,9 C54,14 56,22 56,31 C58,45 47,55 32,55 C17,55 6,45 8,31 Z"/>
                    <Path Fill="#F7BFB4" Opacity="0.82" Data="M16,16 C20,18 23,21 25,25 C21,24 17,25 14,29 C13,24 13,19 16,16 Z"/>
                    <Path Fill="#F7BFB4" Opacity="0.82" Data="M48,16 C44,18 41,21 39,25 C43,24 47,25 50,29 C51,24 51,19 48,16 Z"/>
                    <Ellipse Fill="#3E3834" Width="6.5" Height="8" Canvas.Left="22" Canvas.Top="33"/>
                    <Ellipse Fill="#3E3834" Width="6.5" Height="8" Canvas.Left="36" Canvas.Top="33"/>
                    <Ellipse Fill="#FFFFFF" Width="2.2" Height="2.2" Canvas.Left="24" Canvas.Top="35"/>
                    <Ellipse Fill="#FFFFFF" Width="2.2" Height="2.2" Canvas.Left="38" Canvas.Top="35"/>
                    <Ellipse Fill="#F6BBB1" Width="8" Height="6" Canvas.Left="14" Canvas.Top="42" Opacity="0.72"/>
                    <Ellipse Fill="#F6BBB1" Width="8" Height="6" Canvas.Left="42" Canvas.Top="42" Opacity="0.72"/>
                    <Path Stroke="#3E3834" StrokeThickness="1.9" StrokeStartLineCap="Round" StrokeEndLineCap="Round" Data="M31,41 C32,42 33,42 34,41"/>
                    <Path Stroke="#3E3834" StrokeThickness="1.9" StrokeStartLineCap="Round" StrokeEndLineCap="Round" Data="M32,43 C30,46 27,46 25,43"/>
                    <Path Stroke="#3E3834" StrokeThickness="1.9" StrokeStartLineCap="Round" StrokeEndLineCap="Round" Data="M33,43 C35,46 38,46 40,43"/>
                    <Path Stroke="#CDB3A8" StrokeThickness="1.8" StrokeStartLineCap="Round" StrokeEndLineCap="Round" Data="M18,38 L9,36"/>
                    <Path Stroke="#CDB3A8" StrokeThickness="1.8" StrokeStartLineCap="Round" StrokeEndLineCap="Round" Data="M18,43 L9,46"/>
                    <Path Stroke="#CDB3A8" StrokeThickness="1.8" StrokeStartLineCap="Round" StrokeEndLineCap="Round" Data="M46,38 L55,36"/>
                    <Path Stroke="#CDB3A8" StrokeThickness="1.8" StrokeStartLineCap="Round" StrokeEndLineCap="Round" Data="M46,43 L55,46"/>
                </Canvas>
            </Viewbox>
        </Border>
        <Border x:Name="TailView"
                Visibility="Collapsed"
                Background="#EFFFF8F2"
                BorderBrush="#E5D0C7"
                BorderThickness="1"
                CornerRadius="12"
                Padding="2">
            <Border.Effect>
                <DropShadowEffect BlurRadius="14" ShadowDepth="2" Opacity="0.13" Color="#8A6B63"/>
            </Border.Effect>
            <Viewbox Stretch="Uniform">
                <Canvas Width="24" Height="52">
                    <Path Fill="#FFF6E6" Stroke="#CDB3A8" StrokeThickness="2.2"
                          StrokeStartLineCap="Round" StrokeEndLineCap="Round"
                          Data="M8,46 C19,42 20,28 10,26 C3,25 4,14 15,9 C18,8 20,7 22,6 L22,17 C17,17 13,19 13,23 C25,27 24,45 9,50 Z"/>
                    <Path Stroke="#F3B6AD" StrokeThickness="2" StrokeStartLineCap="Round" StrokeEndLineCap="Round"
                          Data="M13,43 C19,37 17,31 11,29"/>
                </Canvas>
            </Viewbox>
        </Border>
        <Border x:Name="MiniBadge"
                Width="18"
                Height="18"
                HorizontalAlignment="Right"
                VerticalAlignment="Top"
                Background="#EAB5AA"
                CornerRadius="10"
                BorderBrush="#FFF8F2"
                BorderThickness="1">
            <TextBlock x:Name="MiniBadgeText"
                       Text="0"
                       Foreground="#FFFFFF"
                       FontSize="10"
                       FontWeight="SemiBold"
                       HorizontalAlignment="Center"
                       VerticalAlignment="Center"/>
        </Border>
    </Grid>
</Window>
'@

function Get-Element {
    param([string]$Name)
    return $script:Window.FindName($Name)
}

function Set-ButtonStyle {
    param([System.Windows.Controls.Button]$Button)

    $Button.BorderThickness = [System.Windows.Thickness]::new(0)
    $Button.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#DFFFF0EA')
    $Button.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#7E6C66')
    $Button.Cursor = [System.Windows.Input.Cursors]::Hand
    $Button.FontSize = 12
}

function Update-PinTaskButton {
    $button = Get-Element 'TopmostButton'
    if ($null -eq $button) {
        return
    }

    $button.Content = '置顶'
    $button.ToolTip = '把选中的待办移到本组最上面'
    $button.Opacity = if ([string]::IsNullOrWhiteSpace($script:SelectedTaskId)) { 0.55 } else { 1.0 }
}

function Set-MainWindowTopmost {
    param([bool]$Enabled)

    $script:Window.Topmost = $Enabled

    $helper = [System.Windows.Interop.WindowInteropHelper]::new($script:Window)
    $handle = $helper.Handle
    if ($handle -ne [IntPtr]::Zero) {
        $target = if ($Enabled) { [NativeWindowTools]::HWND_TOPMOST } else { [NativeWindowTools]::HWND_NOTOPMOST }
        [NativeWindowTools]::SetWindowPos(
            $handle,
            $target,
            0,
            0,
            0,
            0,
            [NativeWindowTools]::SWP_NOMOVE -bor [NativeWindowTools]::SWP_NOSIZE -bor [NativeWindowTools]::SWP_SHOWWINDOW
        ) | Out-Null
    }

    if ($Enabled) {
        $script:Window.Activate() | Out-Null
    }

    Save-WidgetState
}

function Select-TodoTask {
    param([string]$TaskId)

    $script:SelectedTaskId = $TaskId
    Update-PinTaskButton
}

function Pin-SelectedTodoTask {
    if ([string]::IsNullOrWhiteSpace($script:SelectedTaskId)) {
        return
    }

    $moved = Move-TodoTaskToTop -State $script:State -TaskId $script:SelectedTaskId
    if (-not $moved) {
        $script:SelectedTaskId = $null
        Update-PinTaskButton
        return
    }

    Save-WidgetState
    Render-Tasks
}

function Move-DraggedTodoTaskBefore {
    param(
        [string]$TaskId,
        [string]$BeforeTaskId
    )

    if ([string]::IsNullOrWhiteSpace($TaskId) -or [string]::IsNullOrWhiteSpace($BeforeTaskId)) {
        return
    }

    $moved = Move-TodoTaskBefore -State $script:State -TaskId $TaskId -BeforeTaskId $BeforeTaskId
    if ($moved) {
        $script:SelectedTaskId = $TaskId
        Save-WidgetState
        Render-Tasks
    }
}

function Save-WidgetState {
    $script:State.window.left = $script:Window.Left
    $script:State.window.top = $script:Window.Top
    $script:State.window.width = $script:Window.Width
    $script:State.window.height = $script:Window.Height
    if ($null -ne $script:MiniWindow -and $script:MiniWindow.IsVisible) {
        $script:State.window.miniLeft = $script:MiniWindow.Left
        $script:State.window.miniTop = $script:MiniWindow.Top
    }
    $script:State.window.topmost = $script:Window.Topmost
    Save-TodoState -State $script:State -Path $script:DataPath
}

function Clamp-WindowToWorkArea {
    param([Parameter(Mandatory = $true)][System.Windows.Window]$TargetWindow)

    $workArea = [System.Windows.SystemParameters]::WorkArea
    $TargetWindow.Left = [Math]::Max($workArea.Left + 8, [Math]::Min($TargetWindow.Left, $workArea.Right - $TargetWindow.Width - 8))
    $TargetWindow.Top = [Math]::Max($workArea.Top + 8, [Math]::Min($TargetWindow.Top, $workArea.Bottom - $TargetWindow.Height - 8))
}

function Set-MiniVisualMode {
    param(
        [ValidateSet('cat', 'tail')][string]$Mode,
        [ValidateSet('left', 'right', 'top', 'bottom')][string]$Edge = $script:MiniEdge
    )

    $catFace = $script:MiniWindow.FindName('CatFace')
    $tailView = $script:MiniWindow.FindName('TailView')
    $badge = $script:MiniWindow.FindName('MiniBadge')

    $script:MiniMode = $Mode
    $script:MiniEdge = $Edge

    if ($Mode -eq 'cat') {
        $script:MiniWindow.Width = $script:MiniCatSize
        $script:MiniWindow.Height = $script:MiniCatSize
        $catFace.Visibility = 'Visible'
        $tailView.Visibility = 'Collapsed'
        $tailView.LayoutTransform = $null
        Update-MiniBadge
        return
    }

    $catFace.Visibility = 'Collapsed'
    $tailView.Visibility = 'Visible'
    $badge.Visibility = 'Collapsed'
    $script:MiniExpandedFromTail = $false

    if ($Edge -eq 'top' -or $Edge -eq 'bottom') {
        $script:MiniWindow.Width = $script:MiniTailLong
        $script:MiniWindow.Height = $script:MiniTailShort
        $tailView.LayoutTransform = [System.Windows.Media.RotateTransform]::new(90)
    }
    else {
        $script:MiniWindow.Width = $script:MiniTailShort
        $script:MiniWindow.Height = $script:MiniTailLong
        $tailView.LayoutTransform = $null
    }
}

function Test-MiniShouldSnap {
    if ($null -eq $script:MiniWindow) {
        return $false
    }

    if (-not $script:MiniWindow.IsVisible) {
        return $false
    }

    if ($script:MiniMode -ne 'cat') {
        return $false
    }

    if ($script:SuppressMiniSnap) {
        return $false
    }

    if ($script:MiniExpandedFromTail) {
        return $false
    }

    if ([System.Windows.Input.Mouse]::LeftButton -eq [System.Windows.Input.MouseButtonState]::Pressed) {
        return $false
    }

    return $true
}

function Get-NearestMiniEdge {
    $workArea = [System.Windows.SystemParameters]::WorkArea
    $distances = @(
        [pscustomobject]@{ Edge = 'left'; Distance = [Math]::Abs($script:MiniWindow.Left - $workArea.Left) },
        [pscustomobject]@{ Edge = 'right'; Distance = [Math]::Abs(($script:MiniWindow.Left + $script:MiniWindow.Width) - $workArea.Right) },
        [pscustomobject]@{ Edge = 'top'; Distance = [Math]::Abs($script:MiniWindow.Top - $workArea.Top) },
        [pscustomobject]@{ Edge = 'bottom'; Distance = [Math]::Abs(($script:MiniWindow.Top + $script:MiniWindow.Height) - $workArea.Bottom) }
    )

    $nearest = $distances | Sort-Object Distance | Select-Object -First 1
    if ($nearest.Distance -le $script:MiniSnapDistance) {
        return $nearest.Edge
    }

    return $null
}

function Snap-MiniTailToEdge {
    param([ValidateSet('left', 'right', 'top', 'bottom')][string]$Edge)

    $workArea = [System.Windows.SystemParameters]::WorkArea
    $script:SuppressMiniSnap = $true
    Set-MiniVisualMode -Mode 'tail' -Edge $Edge

    switch ($Edge) {
        'left' {
            $script:MiniWindow.Left = $workArea.Left
            $script:MiniWindow.Top = [Math]::Max($workArea.Top + 12, [Math]::Min($script:MiniWindow.Top, $workArea.Bottom - $script:MiniWindow.Height - 12))
        }
        'right' {
            $script:MiniWindow.Left = $workArea.Right - $script:MiniWindow.Width
            $script:MiniWindow.Top = [Math]::Max($workArea.Top + 12, [Math]::Min($script:MiniWindow.Top, $workArea.Bottom - $script:MiniWindow.Height - 12))
        }
        'top' {
            $script:MiniWindow.Top = $workArea.Top
            $script:MiniWindow.Left = [Math]::Max($workArea.Left + 12, [Math]::Min($script:MiniWindow.Left, $workArea.Right - $script:MiniWindow.Width - 12))
        }
        'bottom' {
            $script:MiniWindow.Top = $workArea.Bottom - $script:MiniWindow.Height
            $script:MiniWindow.Left = [Math]::Max($workArea.Left + 12, [Math]::Min($script:MiniWindow.Left, $workArea.Right - $script:MiniWindow.Width - 12))
        }
    }

    Save-WidgetState
    $script:MiniWindow.Dispatcher.BeginInvoke([action]{
        $script:SuppressMiniSnap = $false
    }, [System.Windows.Threading.DispatcherPriority]::ApplicationIdle) | Out-Null
}

function Try-SnapMiniTail {
    if (-not (Test-MiniShouldSnap)) {
        return
    }

    $edge = Get-NearestMiniEdge
    if ($null -ne $edge) {
        Snap-MiniTailToEdge -Edge $edge
    }
    else {
        Save-WidgetState
    }
}

function Expand-MiniCatFromTail {
    if ($script:MiniMode -ne 'tail') {
        return
    }

    $workArea = [System.Windows.SystemParameters]::WorkArea
    $edge = $script:MiniEdge
    $oldLeft = $script:MiniWindow.Left
    $oldTop = $script:MiniWindow.Top

    $script:SuppressMiniSnap = $true
    $script:MiniExpandedFromTail = $true
    Set-MiniVisualMode -Mode 'cat' -Edge $edge

    switch ($edge) {
        'left' {
            $script:MiniWindow.Left = $workArea.Left + 8
            $script:MiniWindow.Top = $oldTop
        }
        'right' {
            $script:MiniWindow.Left = $workArea.Right - $script:MiniWindow.Width - 8
            $script:MiniWindow.Top = $oldTop
        }
        'top' {
            $script:MiniWindow.Left = $oldLeft
            $script:MiniWindow.Top = $workArea.Top + 8
        }
        'bottom' {
            $script:MiniWindow.Left = $oldLeft
            $script:MiniWindow.Top = $workArea.Bottom - $script:MiniWindow.Height - 8
        }
    }

    Clamp-WindowToWorkArea -TargetWindow $script:MiniWindow
    Save-WidgetState
    $script:MiniWindow.Dispatcher.BeginInvoke([action]{
        $script:SuppressMiniSnap = $false
    }, [System.Windows.Threading.DispatcherPriority]::ApplicationIdle) | Out-Null
}

function Collapse-MiniTailAfterHover {
    if (-not $script:MiniExpandedFromTail) {
        return
    }

    if ($script:MiniMode -ne 'cat') {
        return
    }

    if ([System.Windows.Input.Mouse]::LeftButton -eq [System.Windows.Input.MouseButtonState]::Pressed) {
        return
    }

    Snap-MiniTailToEdge -Edge $script:MiniEdge
}

function Update-MiniBadge {
    if ($null -eq $script:MiniWindow) {
        return
    }

    $remaining = @(@($script:State.dailyTasks) + @($script:State.todayTasks) | Where-Object { -not $_.done }).Count
    $badgeText = $script:MiniWindow.FindName('MiniBadgeText')
    $badge = $script:MiniWindow.FindName('MiniBadge')
    $badgeText.Text = [string]$remaining
    $badge.Visibility = if ($script:MiniMode -eq 'cat' -and $remaining -gt 0) { 'Visible' } else { 'Collapsed' }
}

function Show-MiniWindow {
    Save-WidgetState
    $script:SuppressMiniSnap = $true
    $script:MiniExpandedFromTail = $false
    Set-MiniVisualMode -Mode 'cat' -Edge $script:MiniEdge
    Update-MiniBadge

    if ($null -eq $script:State.window.miniLeft -or $null -eq $script:State.window.miniTop) {
        $workArea = [System.Windows.SystemParameters]::WorkArea
        $script:MiniWindow.Left = $workArea.Right - $script:MiniWindow.Width - 18
        $script:MiniWindow.Top = $workArea.Top + 160
    }
    else {
        $script:MiniWindow.Left = [double]$script:State.window.miniLeft
        $script:MiniWindow.Top = [double]$script:State.window.miniTop
    }

    Clamp-WindowToWorkArea -TargetWindow $script:MiniWindow
    $script:MiniWindow.Show()
    $script:MiniWindow.Activate() | Out-Null
    $script:Window.Hide()
    Save-WidgetState
    $script:MiniWindow.Dispatcher.BeginInvoke([action]{
        $script:SuppressMiniSnap = $false
    }, [System.Windows.Threading.DispatcherPriority]::ApplicationIdle) | Out-Null
}

function Restore-MainWindow {
    Save-WidgetState
    $script:MiniExpandedFromTail = $false
    $script:MiniWindow.Hide()
    $script:Window.Show()
    $script:Window.Activate() | Out-Null
    Clamp-WindowToWorkArea -TargetWindow $script:Window
    Save-WidgetState
}

function Add-ResizeHook {
    $helper = [System.Windows.Interop.WindowInteropHelper]::new($script:Window)
    $source = [System.Windows.Interop.HwndSource]::FromHwnd($helper.Handle)
    $edge = 8

    $script:ResizeHook = [System.Windows.Interop.HwndSourceHook]{
        param(
            [IntPtr]$hwnd,
            [int]$msg,
            [IntPtr]$wParam,
            [IntPtr]$lParam,
            [ref]$handled
        )

        if ($msg -ne 0x0084) {
            return [IntPtr]::Zero
        }

        $value = $lParam.ToInt64()
        $screenX = [int16]($value -band 0xffff)
        $screenY = [int16](($value -shr 16) -band 0xffff)
        $point = $script:Window.PointFromScreen([System.Windows.Point]::new($screenX, $screenY))

        $left = $point.X -le $edge
        $right = $point.X -ge ($script:Window.ActualWidth - $edge)
        $top = $point.Y -le $edge
        $bottom = $point.Y -ge ($script:Window.ActualHeight - $edge)

        $hit = 0
        if ($top -and $left) { $hit = 13 }
        elseif ($top -and $right) { $hit = 14 }
        elseif ($bottom -and $left) { $hit = 16 }
        elseif ($bottom -and $right) { $hit = 17 }
        elseif ($left) { $hit = 10 }
        elseif ($right) { $hit = 11 }
        elseif ($top) { $hit = 12 }
        elseif ($bottom) { $hit = 15 }

        if ($hit -ne 0) {
            $handled.Value = $true
            return [IntPtr]$hit
        }

        return [IntPtr]::Zero
    }

    $source.AddHook($script:ResizeHook)
    $script:HwndSource = $source
}

function New-TaskRow {
    param([Parameter(Mandatory = $true)][object]$Task)

    $border = [System.Windows.Controls.Border]::new()
    $border.Tag = $Task.id
    $border.CornerRadius = [System.Windows.CornerRadius]::new(15)
    $border.Padding = [System.Windows.Thickness]::new(9, 7, 7, 7)
    $border.Margin = [System.Windows.Thickness]::new(0, 0, 0, 7)
    $border.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#DEFFFFFF')
    $border.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#EEE4E0')
    $border.BorderThickness = [System.Windows.Thickness]::new(1)
    $border.Cursor = [System.Windows.Input.Cursors]::Hand
    $border.AllowDrop = $true
    if ($script:SelectedTaskId -eq $Task.id) {
        $border.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#F4FFF0EA')
        $border.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#EAB5AA')
        $border.BorderThickness = [System.Windows.Thickness]::new(2)
    }
    if ($Task.done) {
        $border.Opacity = 0.58
    }

    $grid = [System.Windows.Controls.Grid]::new()
    $grid.ColumnDefinitions.Add([System.Windows.Controls.ColumnDefinition]::new())

    $text = [System.Windows.Controls.TextBlock]::new()
    $text.Text = $Task.title
    $text.FontSize = 13
    $text.TextWrapping = 'Wrap'
    $text.VerticalAlignment = 'Center'
    $text.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString($(if ($Task.done) { '#AFA19C' } else { '#3B3330' }))
    if ($Task.done) {
        $text.TextDecorations = [System.Windows.TextDecorations]::Strikethrough
    }

    $border.Add_MouseLeftButtonDown({
        param($sender, $eventArgs)
        $script:DragStartPoint = $eventArgs.GetPosition($script:Window)
        $script:DragTaskId = [string]$sender.Tag

        if ($eventArgs.ClickCount -eq 2) {
            $task = Find-TodoTask -State $script:State -TaskId ([string]$sender.Tag)
            if ($null -ne $task) {
                Set-TodoTaskDone -State $script:State -TaskId $task.id -Done (-not [bool]$task.done) | Out-Null
                Save-WidgetState
                Render-Tasks
            }
        }
        else {
            Select-TodoTask -TaskId ([string]$sender.Tag)
        }
    })

    $border.Add_MouseMove({
        param($sender, $eventArgs)
        if ($eventArgs.LeftButton -ne [System.Windows.Input.MouseButtonState]::Pressed) {
            return
        }

        if ($null -eq $script:DragStartPoint -or [string]::IsNullOrWhiteSpace($script:DragTaskId)) {
            return
        }

        $currentPoint = $eventArgs.GetPosition($script:Window)
        $deltaX = [Math]::Abs($currentPoint.X - $script:DragStartPoint.X)
        $deltaY = [Math]::Abs($currentPoint.Y - $script:DragStartPoint.Y)

        if ($deltaX -lt [System.Windows.SystemParameters]::MinimumHorizontalDragDistance -and $deltaY -lt [System.Windows.SystemParameters]::MinimumVerticalDragDistance) {
            return
        }

        Select-TodoTask -TaskId $script:DragTaskId
        $script:IsDraggingTask = $true
        [System.Windows.DragDrop]::DoDragDrop($sender, $script:DragTaskId, [System.Windows.DragDropEffects]::Move) | Out-Null
        $script:IsDraggingTask = $false
        $script:DragStartPoint = $null
        $script:DragTaskId = $null
    })

    $border.Add_MouseLeftButtonUp({
        if (-not $script:IsDraggingTask) {
            Render-Tasks
        }
        $script:DragStartPoint = $null
        $script:DragTaskId = $null
    })

    $border.Add_DragEnter({
        param($sender, $eventArgs)
        if ($eventArgs.Data.GetDataPresent([string])) {
            $draggedId = [string]$eventArgs.Data.GetData([string])
            $eventArgs.Effects = if ($draggedId -ne [string]$sender.Tag) { [System.Windows.DragDropEffects]::Move } else { [System.Windows.DragDropEffects]::None }
        }
        else {
            $eventArgs.Effects = [System.Windows.DragDropEffects]::None
        }
        $eventArgs.Handled = $true
    })

    $border.Add_DragOver({
        param($sender, $eventArgs)
        if ($eventArgs.Data.GetDataPresent([string])) {
            $draggedId = [string]$eventArgs.Data.GetData([string])
            $eventArgs.Effects = if ($draggedId -ne [string]$sender.Tag) { [System.Windows.DragDropEffects]::Move } else { [System.Windows.DragDropEffects]::None }
        }
        else {
            $eventArgs.Effects = [System.Windows.DragDropEffects]::None
        }
        $eventArgs.Handled = $true
    })

    $border.Add_Drop({
        param($sender, $eventArgs)
        if (-not $eventArgs.Data.GetDataPresent([string])) {
            return
        }

        $draggedId = [string]$eventArgs.Data.GetData([string])
        $targetId = [string]$sender.Tag
        Move-DraggedTodoTaskBefore -TaskId $draggedId -BeforeTaskId $targetId
        $eventArgs.Handled = $true
    })

    $grid.Children.Add($text) | Out-Null
    $border.Child = $grid
    return $border
}

function Render-Tasks {
    $dailyList = Get-Element 'DailyList'
    $todayList = Get-Element 'TodayList'
    $emptyText = Get-Element 'EmptyText'
    $dailyCountText = Get-Element 'DailyCountText'
    $todayCountText = Get-Element 'TodayCountText'
    $dateText = Get-Element 'DateText'

    $dailyList.Children.Clear()
    $todayList.Children.Clear()

    foreach ($task in @($script:State.dailyTasks)) {
        $dailyList.Children.Add((New-TaskRow -Task $task)) | Out-Null
    }

    foreach ($task in @($script:State.todayTasks)) {
        $todayList.Children.Add((New-TaskRow -Task $task)) | Out-Null
    }

    $dailyDone = @($script:State.dailyTasks | Where-Object { $_.done }).Count
    $todayDone = @($script:State.todayTasks | Where-Object { $_.done }).Count
    $dailyCountText.Text = "$dailyDone / $(@($script:State.dailyTasks).Count)"
    $todayCountText.Text = "$todayDone / $(@($script:State.todayTasks).Count)"
    $dateText.Text = (Get-Date).ToString('yyyy.MM.dd dddd', [Globalization.CultureInfo]::GetCultureInfo('zh-CN'))
    Update-MiniBadge

    if ((@($script:State.dailyTasks).Count + @($script:State.todayTasks).Count) -eq 0) {
        $emptyText.Visibility = 'Visible'
    }
    else {
        $emptyText.Visibility = 'Collapsed'
    }

    Update-PinTaskButton
}

function Add-TaskFromInput {
    $input = Get-Element 'TaskInput'
    $kindPicker = Get-Element 'KindPicker'
    $title = $input.Text.Trim()

    if ([string]::IsNullOrWhiteSpace($title)) {
        return
    }

    $selected = $kindPicker.SelectedItem
    $kind = if ($null -ne $selected -and $null -ne $selected.Tag) { [string]$selected.Tag } else { 'today' }
    Add-TodoTask -State $script:State -Title $title -Kind $kind | Out-Null
    $input.Clear()
    Save-WidgetState
    Render-Tasks
}

$reader = [System.Xml.XmlNodeReader]::new([xml]$xaml)
$script:Window = [Windows.Markup.XamlReader]::Load($reader)

$miniReader = [System.Xml.XmlNodeReader]::new([xml]$miniXaml)
$script:MiniWindow = [Windows.Markup.XamlReader]::Load($miniReader)

foreach ($buttonName in @('TopmostButton', 'MinimizeButton', 'CloseButton', 'AddButton')) {
    Set-ButtonStyle -Button (Get-Element $buttonName)
}

$script:Window.Add_MouseDown({
    $script:Window.Activate() | Out-Null
})

(Get-Element 'HeaderBar').Add_MouseLeftButtonDown({
    param($sender, $eventArgs)
    if ($eventArgs.ClickCount -eq 1 -and $eventArgs.LeftButton -eq [System.Windows.Input.MouseButtonState]::Pressed) {
        try {
            $script:Window.DragMove()
            Save-WidgetState
        }
        catch {
        }
    }
})

(Get-Element 'AddButton').Add_Click({ Add-TaskFromInput })
(Get-Element 'TaskInput').Add_KeyDown({
    param($sender, $eventArgs)
    if ($eventArgs.Key -eq [System.Windows.Input.Key]::Enter) {
        Add-TaskFromInput
    }
})

(Get-Element 'TopmostButton').Add_Click({
    Pin-SelectedTodoTask
})

(Get-Element 'MinimizeButton').Add_Click({
    Show-MiniWindow
})

(Get-Element 'CloseButton').Add_Click({
    Save-WidgetState
    $script:Window.Close()
})

$script:Window.Add_Loaded({
    $script:Window.Width = [double]$script:State.window.width
    $script:Window.Height = [double]$script:State.window.height
    $script:Window.Topmost = [bool]$script:State.window.topmost
    Update-PinTaskButton

    $workArea = [System.Windows.SystemParameters]::WorkArea
    if ($null -ne $script:State.window.left -and $null -ne $script:State.window.top) {
        $script:Window.Left = [double]$script:State.window.left
        $script:Window.Top = [double]$script:State.window.top
    }
    else {
        $script:Window.Left = $workArea.Right - $script:Window.Width - 24
        $script:Window.Top = $workArea.Top + 44
    }

    Clamp-WindowToWorkArea -TargetWindow $script:Window

    Render-Tasks
    Set-MainWindowTopmost -Enabled ([bool]$script:State.window.topmost)
    Save-WidgetState

    if ($MiniSmokeTest) {
        $script:Window.Dispatcher.BeginInvoke([action]{
            Show-MiniWindow
            Snap-MiniTailToEdge -Edge 'right'
            Expand-MiniCatFromTail
            Collapse-MiniTailAfterHover
            Expand-MiniCatFromTail
            $script:Window.Dispatcher.BeginInvoke([action]{
                Restore-MainWindow
                Save-WidgetState
                $script:Window.Close()
            }, [System.Windows.Threading.DispatcherPriority]::ApplicationIdle) | Out-Null
        }, [System.Windows.Threading.DispatcherPriority]::ApplicationIdle) | Out-Null
    }
    elseif ($SmokeTest) {
        $script:Window.Dispatcher.BeginInvoke([action]{
            Save-WidgetState
            $script:Window.Close()
        }, [System.Windows.Threading.DispatcherPriority]::ApplicationIdle) | Out-Null
    }
})

$script:Window.Add_SourceInitialized({
    Add-ResizeHook
})

$script:Window.Add_SizeChanged({
    if (-not $SmokeTest -and $script:Window.IsVisible) {
        Save-WidgetState
    }
})

$script:Window.Add_Closing({
    Save-WidgetState
    if ($null -ne $script:MiniWindow) {
        $script:MiniWindow.Close()
    }
    if ($null -ne $script:App) {
        $script:App.Shutdown()
    }
})

$script:MiniWindow.Add_MouseLeftButtonDown({
    param($sender, $eventArgs)
    if ($eventArgs.ClickCount -eq 2) {
        if ($script:MiniMode -eq 'cat') {
            $script:MiniExpandedFromTail = $false
            Restore-MainWindow
        }
        return
    }

    if ($script:MiniExpandedFromTail) {
        return
    }

    if ($eventArgs.LeftButton -eq [System.Windows.Input.MouseButtonState]::Pressed) {
        try {
            $script:MiniWindow.DragMove()
            Clamp-WindowToWorkArea -TargetWindow $script:MiniWindow
            Save-WidgetState
            $script:MiniWindow.Dispatcher.BeginInvoke([action]{
                Try-SnapMiniTail
            }, [System.Windows.Threading.DispatcherPriority]::ApplicationIdle) | Out-Null
        }
        catch {
        }
    }
})

$script:MiniWindow.Add_MouseLeftButtonUp({
    if (-not $script:MiniExpandedFromTail) {
        Try-SnapMiniTail
    }
})

$script:MiniWindow.Add_LocationChanged({
    if ($script:MiniMode -eq 'cat' -and -not $script:SuppressMiniSnap) {
        $script:MiniWindow.Dispatcher.BeginInvoke([action]{
            Try-SnapMiniTail
        }, [System.Windows.Threading.DispatcherPriority]::ApplicationIdle) | Out-Null
    }
})

$script:MiniWindow.Add_MouseEnter({
    Expand-MiniCatFromTail
})

$script:MiniWindow.Add_MouseLeave({
    Collapse-MiniTailAfterHover
})

$script:MiniWindow.Add_Closing({
    Save-WidgetState
})

$script:App = [System.Windows.Application]::new()
$script:App.ShutdownMode = [System.Windows.ShutdownMode]::OnExplicitShutdown
[void]$script:App.Run($script:Window)
