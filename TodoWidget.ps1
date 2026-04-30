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
$script:SelectedDate = Get-TodoDateStamp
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
    <Border Background="#FFF7F4"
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

                <StackPanel ClipToBounds="True">
                    <TextBlock x:Name="HeaderTitle"
                               Text="今日待办"
                               Foreground="#2F2A28"
                               FontSize="24"
                               FontWeight="SemiBold"
                               TextTrimming="CharacterEllipsis"/>
                    <TextBlock x:Name="DateText"
                               Foreground="#9B8C87"
                               FontSize="12"
                               Margin="2,2,0,0"/>
                </StackPanel>

                <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Top">
                    <Button x:Name="CalendarButton" Content="日历" Width="38" Height="26" Margin="0,0,5,0"/>
                    <Button x:Name="TopmostButton" Content="置顶" Width="44" Height="26" Margin="0,0,5,0"/>
                    <Button x:Name="MinimizeButton" Content="猫猫" Width="38" Height="26" Margin="0,0,5,0"/>
                    <Button x:Name="CloseButton" Content="关" Width="30" Height="26"/>
                </StackPanel>
            </Grid>

            <Border Grid.Row="1"
                    Background="#FFF3EF"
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
                        <TextBlock Text="当天" Foreground="#A88C84" FontSize="11"/>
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
                    <TextBlock Text="当天事项" Foreground="#B09F99" FontSize="11" FontWeight="SemiBold" Margin="2,10,0,6"/>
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
                    Background="#FFFFFF"
                    BorderBrush="#EADDD8"
                    BorderThickness="1"
                    CornerRadius="18"
                    Padding="8"
                    Margin="0,10,0,0">
                <Grid>
                    <Grid.RowDefinitions>
                        <RowDefinition Height="Auto"/>
                        <RowDefinition Height="Auto"/>
                    </Grid.RowDefinitions>
                    <Grid.ColumnDefinitions>
                        <ColumnDefinition Width="*"/>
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
                              Grid.Row="1"
                              Grid.Column="0"
                              SelectedIndex="0"
                              Width="82"
                              HorizontalAlignment="Left"
                              BorderThickness="0"
                              Background="#E8FFF6F2"
                              Foreground="#6F625E"
                              Margin="0,8,0,0">
                        <ComboBoxItem Content="当天" Tag="today"/>
                        <ComboBoxItem Content="明天" Tag="tomorrow"/>
                        <ComboBoxItem Content="每日" Tag="daily"/>
                        <ComboBoxItem Content="选日" Tag="date"/>
                    </ComboBox>

                    <DatePicker x:Name="TaskDatePicker"
                                Grid.Row="1"
                                Grid.Column="0"
                                Width="128"
                                HorizontalAlignment="Left"
                                Margin="90,8,0,0"
                                Visibility="Collapsed"/>

                    <Button x:Name="AddButton"
                            Grid.Column="1"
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

function Get-SelectedTodoDateTime {
    return [datetime]$script:SelectedDate
}

function Update-TaskDatePickerVisibility {
    $kindPicker = Get-Element 'KindPicker'
    $datePicker = Get-Element 'TaskDatePicker'
    if ($null -eq $kindPicker -or $null -eq $datePicker) {
        return
    }

    $selected = $kindPicker.SelectedItem
    $kind = if ($null -ne $selected -and $null -ne $selected.Tag) { [string]$selected.Tag } else { 'today' }
    $datePicker.Visibility = if ($kind -eq 'date') { 'Visible' } else { 'Collapsed' }
    if ($null -eq $datePicker.SelectedDate) {
        $datePicker.SelectedDate = Get-SelectedTodoDateTime
    }
}

function Show-TextEditDialog {
    param(
        [Parameter(Mandatory = $true)][string]$Title,
        [Parameter(Mandatory = $true)][string]$Prompt,
        [string]$InitialText = '',
        [switch]$Multiline
    )

    $dialog = [System.Windows.Window]::new()
    $dialog.Title = $Title
    $dialog.Width = 320
    $dialog.Height = if ($Multiline) { 220 } else { 165 }
    $dialog.ResizeMode = 'NoResize'
    $dialog.WindowStartupLocation = 'CenterOwner'
    $dialog.Owner = $script:Window
    $dialog.FontFamily = [System.Windows.Media.FontFamily]::new('Microsoft YaHei UI')

    $root = [System.Windows.Controls.Grid]::new()
    $root.Margin = [System.Windows.Thickness]::new(14)
    $root.RowDefinitions.Add([System.Windows.Controls.RowDefinition]::new()) | Out-Null
    $root.RowDefinitions.Add([System.Windows.Controls.RowDefinition]::new()) | Out-Null
    $root.RowDefinitions.Add([System.Windows.Controls.RowDefinition]::new()) | Out-Null
    $root.RowDefinitions[0].Height = [System.Windows.GridLength]::Auto
    $root.RowDefinitions[1].Height = [System.Windows.GridLength]::new(1, [System.Windows.GridUnitType]::Star)
    $root.RowDefinitions[2].Height = [System.Windows.GridLength]::Auto

    $label = [System.Windows.Controls.TextBlock]::new()
    $label.Text = $Prompt
    $label.Margin = [System.Windows.Thickness]::new(0, 0, 0, 8)
    $label.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#5F5652')
    [System.Windows.Controls.Grid]::SetRow($label, 0)
    $root.Children.Add($label) | Out-Null

    $textBox = [System.Windows.Controls.TextBox]::new()
    $textBox.Text = $InitialText
    $textBox.FontSize = 13
    $textBox.Padding = [System.Windows.Thickness]::new(8)
    $textBox.AcceptsReturn = [bool]$Multiline
    $textBox.TextWrapping = 'Wrap'
    $textBox.VerticalScrollBarVisibility = if ($Multiline) { 'Auto' } else { 'Disabled' }
    [System.Windows.Controls.Grid]::SetRow($textBox, 1)
    $root.Children.Add($textBox) | Out-Null

    $buttons = [System.Windows.Controls.StackPanel]::new()
    $buttons.Orientation = 'Horizontal'
    $buttons.HorizontalAlignment = 'Right'
    $buttons.Margin = [System.Windows.Thickness]::new(0, 12, 0, 0)

    $okButton = [System.Windows.Controls.Button]::new()
    $okButton.Content = '确定'
    $okButton.Width = 64
    $okButton.Height = 28
    $okButton.Margin = [System.Windows.Thickness]::new(0, 0, 8, 0)

    $cancelButton = [System.Windows.Controls.Button]::new()
    $cancelButton.Content = '取消'
    $cancelButton.Width = 64
    $cancelButton.Height = 28

    $script:TextDialogResult = $null
    $okButton.Add_Click({
        $script:TextDialogResult = $textBox.Text
        $dialog.DialogResult = $true
        $dialog.Close()
    })
    $cancelButton.Add_Click({
        $script:TextDialogResult = $null
        $dialog.DialogResult = $false
        $dialog.Close()
    })

    $buttons.Children.Add($okButton) | Out-Null
    $buttons.Children.Add($cancelButton) | Out-Null
    [System.Windows.Controls.Grid]::SetRow($buttons, 2)
    $root.Children.Add($buttons) | Out-Null

    $dialog.Content = $root
    $dialog.Add_Loaded({ $textBox.Focus() | Out-Null; $textBox.SelectAll() })
    $dialog.ShowDialog() | Out-Null
    return $script:TextDialogResult
}

function Show-CalendarDialog {
    $dialog = [System.Windows.Window]::new()
    $dialog.Title = '选择日期'
    $dialog.Width = 300
    $dialog.Height = 330
    $dialog.ResizeMode = 'NoResize'
    $dialog.WindowStartupLocation = 'CenterOwner'
    $dialog.Owner = $script:Window
    $dialog.FontFamily = [System.Windows.Media.FontFamily]::new('Microsoft YaHei UI')

    $root = [System.Windows.Controls.DockPanel]::new()
    $root.Margin = [System.Windows.Thickness]::new(12)

    $calendar = [System.Windows.Controls.Calendar]::new()
    $calendar.SelectedDate = Get-SelectedTodoDateTime
    $calendar.DisplayDate = Get-SelectedTodoDateTime
    [System.Windows.Controls.DockPanel]::SetDock($calendar, 'Top')
    $root.Children.Add($calendar) | Out-Null

    $buttons = [System.Windows.Controls.StackPanel]::new()
    $buttons.Orientation = 'Horizontal'
    $buttons.HorizontalAlignment = 'Right'
    $buttons.Margin = [System.Windows.Thickness]::new(0, 10, 0, 0)

    $todayButton = [System.Windows.Controls.Button]::new()
    $todayButton.Content = '今天'
    $todayButton.Width = 58
    $todayButton.Height = 28
    $todayButton.Margin = [System.Windows.Thickness]::new(0, 0, 8, 0)

    $okButton = [System.Windows.Controls.Button]::new()
    $okButton.Content = '确定'
    $okButton.Width = 58
    $okButton.Height = 28
    $okButton.Margin = [System.Windows.Thickness]::new(0, 0, 8, 0)

    $cancelButton = [System.Windows.Controls.Button]::new()
    $cancelButton.Content = '取消'
    $cancelButton.Width = 58
    $cancelButton.Height = 28

    $todayButton.Add_Click({
        $calendar.SelectedDate = (Get-Date).Date
        $calendar.DisplayDate = (Get-Date).Date
    })
    $okButton.Add_Click({
        if ($null -ne $calendar.SelectedDate) {
            $script:SelectedDate = ConvertTo-TodoDateStamp -Value $calendar.SelectedDate
        }
        $dialog.DialogResult = $true
        $dialog.Close()
    })
    $cancelButton.Add_Click({
        $dialog.DialogResult = $false
        $dialog.Close()
    })

    $buttons.Children.Add($todayButton) | Out-Null
    $buttons.Children.Add($okButton) | Out-Null
    $buttons.Children.Add($cancelButton) | Out-Null
    [System.Windows.Controls.DockPanel]::SetDock($buttons, 'Bottom')
    $root.Children.Add($buttons) | Out-Null

    $dialog.Content = $root
    if ($dialog.ShowDialog()) {
        Render-Tasks
    }
}

function Edit-TodoTaskTitle {
    param([Parameter(Mandatory = $true)][string]$TaskId)

    $task = Find-TodoTask -State $script:State -TaskId $TaskId
    if ($null -eq $task) {
        return
    }

    $newTitle = Show-TextEditDialog -Title '修改任务' -Prompt '任务内容' -InitialText $task.title
    if ($null -eq $newTitle) {
        return
    }

    if (Set-TodoTaskTitle -State $script:State -TaskId $TaskId -Title $newTitle) {
        Save-WidgetState
        Render-Tasks
    }
}

function Edit-TodoTaskComment {
    param([Parameter(Mandatory = $true)][string]$TaskId)

    $task = Find-TodoTask -State $script:State -TaskId $TaskId
    if ($null -eq $task) {
        return
    }

    $newComment = Show-TextEditDialog -Title '任务评论' -Prompt '评论；留空即可清除' -InitialText $task.comment -Multiline
    if ($null -eq $newComment) {
        return
    }

    if (Set-TodoTaskComment -State $script:State -TaskId $TaskId -Comment $newComment) {
        Save-WidgetState
        Render-Tasks
    }
}

function Copy-TodoTaskTitle {
    param([Parameter(Mandatory = $true)][string]$TaskId)

    $task = Find-TodoTask -State $script:State -TaskId $TaskId
    if ($null -eq $task) {
        return
    }

    $text = [string]$task.title
    if ([string]::IsNullOrEmpty($text)) {
        return
    }

    $copied = $false
    for ($attempt = 1; $attempt -le 6; $attempt++) {
        try {
            [System.Windows.Clipboard]::SetDataObject($text, $true)
            $copied = $true
            break
        }
        catch {
            Start-Sleep -Milliseconds (40 * $attempt)
        }
    }

    if (-not $copied) {
        try {
            Set-Clipboard -Value $text
        }
        catch {
            [System.Windows.MessageBox]::Show(
                '复制失败：剪贴板暂时被其他程序占用。',
                '每日待办',
                [System.Windows.MessageBoxButton]::OK,
                [System.Windows.MessageBoxImage]::Warning
            ) | Out-Null
        }
    }
}

function Delete-TodoTask {
    param([Parameter(Mandatory = $true)][string]$TaskId)

    if (Remove-TodoTask -State $script:State -TaskId $TaskId) {
        if ($script:SelectedTaskId -eq $TaskId) {
            $script:SelectedTaskId = $null
        }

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

    $today = Get-TodoDateStamp
    $dailyRemaining = @($script:State.dailyTasks | Where-Object {
        -not (Get-TodoTaskDoneForDate -State $script:State -TaskId $_.id -Date $today)
    }).Count
    $todayRemaining = @(Get-TodoTasksForDate -State $script:State -Date $today | Where-Object { -not $_.done }).Count
    $remaining = $dailyRemaining + $todayRemaining
    $badgeText = $script:MiniWindow.FindName('MiniBadgeText')
    $badge = $script:MiniWindow.FindName('MiniBadge')
    $badgeText.Text = [string]$remaining
    $badge.Visibility = if ($script:MiniMode -eq 'cat' -and $remaining -gt 0) { 'Visible' } else { 'Collapsed' }
}

function Show-MiniWindow {
    Save-WidgetState
    $script:SuppressMiniSnap = $true
    $script:MiniExpandedFromTail = $false
    Set-MiniVisualMode -Mode 'tail' -Edge $script:MiniEdge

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
    Snap-MiniTailToEdge -Edge $script:MiniEdge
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

    $isDone = if ($Task.kind -eq 'daily') {
        Get-TodoTaskDoneForDate -State $script:State -TaskId $Task.id -Date $script:SelectedDate
    }
    else {
        [bool]$Task.done
    }

    $border = [System.Windows.Controls.Border]::new()
    $border.Tag = $Task.id
    $border.CornerRadius = [System.Windows.CornerRadius]::new(12)
    $border.Padding = [System.Windows.Thickness]::new(9, 7, 7, 7)
    $border.Margin = [System.Windows.Thickness]::new(0, 0, 0, 12)
    $border.MinHeight = 54
    $border.Height = 54
    $border.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#FFFFFF')
    $border.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#E5DAD4')
    $border.BorderThickness = [System.Windows.Thickness]::new(1)
    $border.Cursor = [System.Windows.Input.Cursors]::Hand
    $border.AllowDrop = $true
    if ($script:SelectedTaskId -eq $Task.id) {
        $border.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#F4FFF0EA')
        $border.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#EAB5AA')
        $border.BorderThickness = [System.Windows.Thickness]::new(1)
    }
    if ($isDone) {
        $border.Opacity = 0.58
    }

    $grid = [System.Windows.Controls.Grid]::new()
    $grid.ColumnDefinitions.Add([System.Windows.Controls.ColumnDefinition]::new()) | Out-Null
    $grid.ColumnDefinitions.Add([System.Windows.Controls.ColumnDefinition]::new()) | Out-Null
    $grid.ColumnDefinitions.Add([System.Windows.Controls.ColumnDefinition]::new()) | Out-Null
    $grid.ColumnDefinitions[0].Width = [System.Windows.GridLength]::new(26)
    $grid.ColumnDefinitions[1].Width = [System.Windows.GridLength]::new(1, [System.Windows.GridUnitType]::Star)
    $grid.ColumnDefinitions[2].Width = [System.Windows.GridLength]::new(34)

    $statusBorder = [System.Windows.Controls.Border]::new()
    $statusBorder.Width = 18
    $statusBorder.Height = 18
    $statusBorder.CornerRadius = [System.Windows.CornerRadius]::new(9)
    $statusBorder.BorderThickness = [System.Windows.Thickness]::new(1)
    $statusBorder.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString($(if ($isDone) { '#AFA19C' } else { '#E3CFC6' }))
    $statusBorder.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString($(if ($isDone) { '#F0E9E6' } else { '#FFF8F4' }))
    $statusBorder.VerticalAlignment = 'Center'
    $statusBorder.Margin = [System.Windows.Thickness]::new(0, 0, 7, 0)

    $statusText = [System.Windows.Controls.TextBlock]::new()
    $statusText.Text = if ($isDone) { '✓' } else { '' }
    $statusText.FontSize = 12
    $statusText.FontWeight = 'SemiBold'
    $statusText.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#8E7F79')
    $statusText.HorizontalAlignment = 'Center'
    $statusText.VerticalAlignment = 'Center'
    $statusBorder.Child = $statusText
    [System.Windows.Controls.Grid]::SetColumn($statusBorder, 0)
    $grid.Children.Add($statusBorder) | Out-Null

    $stack = [System.Windows.Controls.StackPanel]::new()
    $stack.ClipToBounds = $true
    $stack.VerticalAlignment = 'Center'
    [System.Windows.Controls.Grid]::SetColumn($stack, 1)

    $text = [System.Windows.Controls.TextBlock]::new()
    $text.Text = $Task.title
    $text.FontSize = 13
    $text.TextWrapping = 'NoWrap'
    $text.TextTrimming = 'CharacterEllipsis'
    $text.MaxHeight = 18
    $text.ToolTip = $Task.title
    $text.VerticalAlignment = 'Center'
    $text.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString($(if ($isDone) { '#AFA19C' } else { '#3B3330' }))
    if ($isDone) {
        $text.TextDecorations = [System.Windows.TextDecorations]::Strikethrough
    }

    $stack.Children.Add($text) | Out-Null

    $metaText = [System.Windows.Controls.TextBlock]::new()
    $metaText.FontSize = 10
    $metaText.TextWrapping = 'NoWrap'
    $metaText.TextTrimming = 'CharacterEllipsis'
    $metaText.MaxHeight = 14
    $metaText.Margin = [System.Windows.Thickness]::new(0, 2, 0, 0)
    $metaText.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#A4938D')
    $createdTime = ''
    try {
        if (-not [string]::IsNullOrWhiteSpace([string]$Task.createdAt)) {
            $createdTime = ([datetime]$Task.createdAt).ToString('HH:mm')
        }
    }
    catch {
        $createdTime = ''
    }
    if (-not [string]::IsNullOrWhiteSpace([string]$Task.comment)) {
        $metaText.Text = "$(if ($createdTime) { "$createdTime  " } else { '' })$($Task.comment)"
        $metaText.ToolTip = [string]$Task.comment
    }
    else {
        $metaText.Text = if ($createdTime) { "添加于 $createdTime" } else { '单独任务' }
    }
    $stack.Children.Add($metaText) | Out-Null

    $editButton = [System.Windows.Controls.Button]::new()
    $editButton.Content = '改'
    $editButton.ToolTip = '修改任务内容'
    $editButton.Tag = $Task.id
    $editButton.Width = 28
    $editButton.Height = 24
    $editButton.Margin = [System.Windows.Thickness]::new(6, 0, 0, 0)
    $editButton.VerticalAlignment = 'Center'
    $editButton.BorderThickness = [System.Windows.Thickness]::new(0)
    $editButton.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#FFF1EA')
    $editButton.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#7E6C66')
    $editButton.Cursor = [System.Windows.Input.Cursors]::Hand
    $editButton.FontSize = 12
    $editButton.Add_Click({
        param($sender, $eventArgs)
        Edit-TodoTaskTitle -TaskId ([string]$sender.Tag)
        $eventArgs.Handled = $true
    })
    [System.Windows.Controls.Grid]::SetColumn($editButton, 2)
    $grid.Children.Add($stack) | Out-Null
    $grid.Children.Add($editButton) | Out-Null

    $contextMenu = [System.Windows.Controls.ContextMenu]::new()
    $commentItem = [System.Windows.Controls.MenuItem]::new()
    $commentItem.Header = '评论'
    $commentItem.Tag = $Task.id
    $copyItem = [System.Windows.Controls.MenuItem]::new()
    $copyItem.Header = '复制任务内容'
    $copyItem.Tag = $Task.id
    $editItem = [System.Windows.Controls.MenuItem]::new()
    $editItem.Header = '修改'
    $editItem.Tag = $Task.id
    $deleteItem = [System.Windows.Controls.MenuItem]::new()
    $deleteItem.Header = '删除'
    $deleteItem.Tag = $Task.id

    $commentItem.Add_Click({
        param($sender, $eventArgs)
        Edit-TodoTaskComment -TaskId ([string]$sender.Tag)
    })
    $copyItem.Add_Click({
        param($sender, $eventArgs)
        Copy-TodoTaskTitle -TaskId ([string]$sender.Tag)
    })
    $editItem.Add_Click({
        param($sender, $eventArgs)
        Edit-TodoTaskTitle -TaskId ([string]$sender.Tag)
    })
    $deleteItem.Add_Click({
        param($sender, $eventArgs)
        Delete-TodoTask -TaskId ([string]$sender.Tag)
    })

    $contextMenu.Items.Add($commentItem) | Out-Null
    $contextMenu.Items.Add($copyItem) | Out-Null
    $contextMenu.Items.Add($editItem) | Out-Null
    $contextMenu.Items.Add($deleteItem) | Out-Null
    $border.ContextMenu = $contextMenu

    $border.Add_MouseRightButtonDown({
        param($sender, $eventArgs)
        Select-TodoTask -TaskId ([string]$sender.Tag)
    })

    $border.Add_MouseLeftButtonDown({
        param($sender, $eventArgs)
        $script:DragStartPoint = $eventArgs.GetPosition($script:Window)
        $script:DragTaskId = [string]$sender.Tag

        if ($eventArgs.ClickCount -eq 2) {
            $task = Find-TodoTask -State $script:State -TaskId ([string]$sender.Tag)
            if ($null -ne $task) {
                $currentDone = if ($task.kind -eq 'daily') {
                    Get-TodoTaskDoneForDate -State $script:State -TaskId $task.id -Date $script:SelectedDate
                }
                else {
                    [bool]$task.done
                }
                Set-TodoTaskDone -State $script:State -TaskId $task.id -Done (-not $currentDone) -Date $script:SelectedDate | Out-Null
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
    $headerTitle = Get-Element 'HeaderTitle'
    $kindPicker = Get-Element 'KindPicker'
    $datePicker = Get-Element 'TaskDatePicker'

    $dailyList.Children.Clear()
    $todayList.Children.Clear()
    $datedTasks = @(Get-TodoTasksForDate -State $script:State -Date $script:SelectedDate)
    if ($null -ne $datePicker) {
        $selectedKind = if ($null -ne $kindPicker -and $null -ne $kindPicker.SelectedItem -and $null -ne $kindPicker.SelectedItem.Tag) { [string]$kindPicker.SelectedItem.Tag } else { 'today' }
        if ($selectedKind -ne 'date') {
            $datePicker.SelectedDate = Get-SelectedTodoDateTime
        }
    }

    foreach ($task in @($script:State.dailyTasks)) {
        $dailyList.Children.Add((New-TaskRow -Task $task)) | Out-Null
    }

    foreach ($task in $datedTasks) {
        $todayList.Children.Add((New-TaskRow -Task $task)) | Out-Null
    }

    $dailyDone = @($script:State.dailyTasks | Where-Object {
        Get-TodoTaskDoneForDate -State $script:State -TaskId $_.id -Date $script:SelectedDate
    }).Count
    $todayDone = @($datedTasks | Where-Object { $_.done }).Count
    $dailyCountText.Text = "$dailyDone / $(@($script:State.dailyTasks).Count)"
    $todayCountText.Text = "$todayDone / $(@($datedTasks).Count)"
    $selectedDateTime = Get-SelectedTodoDateTime
    $today = Get-TodoDateStamp
    $headerTitle.Text = if ($script:SelectedDate -eq $today) { '今日待办' } else { $selectedDateTime.ToString('MM.dd 待办') }
    $dateText.Text = $selectedDateTime.ToString('yyyy.MM.dd dddd', [Globalization.CultureInfo]::GetCultureInfo('zh-CN'))
    Update-MiniBadge

    if ((@($script:State.dailyTasks).Count + @($datedTasks).Count) -eq 0) {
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
    $datePicker = Get-Element 'TaskDatePicker'
    $titles = @($input.Text -split "\r?\n" | ForEach-Object { $_.Trim() } | Where-Object {
        -not [string]::IsNullOrWhiteSpace($_)
    })

    if ($titles.Count -eq 0) {
        return
    }

    $selected = $kindPicker.SelectedItem
    $kindTag = if ($null -ne $selected -and $null -ne $selected.Tag) { [string]$selected.Tag } else { 'today' }
    $kind = if ($kindTag -eq 'daily') { 'daily' } else { 'today' }
    $dueDate = $script:SelectedDate
    if ($kindTag -eq 'tomorrow') {
        $dueDate = (Get-SelectedTodoDateTime).Date.AddDays(1).ToString('yyyy-MM-dd')
    }
    elseif ($kindTag -eq 'date') {
        if ($null -ne $datePicker -and $null -ne $datePicker.SelectedDate) {
            $dueDate = ConvertTo-TodoDateStamp -Value $datePicker.SelectedDate
        }
    }

    foreach ($title in $titles) {
        $newTask = Add-TodoTask -State $script:State -Title $title -Kind $kind -DueDate $dueDate
        $script:SelectedTaskId = $newTask.id
    }
    if ($kind -ne 'daily') {
        $script:SelectedDate = $dueDate
    }
    $input.Clear()
    Save-WidgetState
    Render-Tasks
}

$reader = [System.Xml.XmlNodeReader]::new([xml]$xaml)
$script:Window = [Windows.Markup.XamlReader]::Load($reader)

$miniReader = [System.Xml.XmlNodeReader]::new([xml]$miniXaml)
$script:MiniWindow = [Windows.Markup.XamlReader]::Load($miniReader)

foreach ($buttonName in @('CalendarButton', 'TopmostButton', 'MinimizeButton', 'CloseButton', 'AddButton')) {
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
(Get-Element 'CalendarButton').Add_Click({ Show-CalendarDialog })
(Get-Element 'KindPicker').Add_SelectionChanged({ Update-TaskDatePickerVisibility })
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
    (Get-Element 'TaskDatePicker').SelectedDate = Get-SelectedTodoDateTime
    Update-TaskDatePickerVisibility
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
        Restore-MainWindow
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
