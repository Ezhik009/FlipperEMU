param([string]$InstallDirectory)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
$payload = Join-Path $PSScriptRoot 'FlipperZeroEmu-Windows.zip'
if (-not (Test-Path -LiteralPath $payload)) { throw "Installer payload is missing: $payload" }
if ([string]::IsNullOrWhiteSpace($InstallDirectory)) {
    $InstallDirectory = Join-Path $env:LOCALAPPDATA 'Programs\FlipperZeroEmu'
}
[xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" Title="Flipper Zero Emulator Setup" Height="470" Width="720" ResizeMode="NoResize" WindowStartupLocation="CenterScreen" Background="#F1F1F3" FontFamily="Segoe UI" Foreground="#222222">
 <Grid><Grid.ColumnDefinitions><ColumnDefinition Width="220"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
  <Border Background="#F36B21"><StackPanel Margin="25"><TextBlock Text="FLIPPER" Foreground="White" FontSize="14" FontWeight="Bold"/><TextBlock Text="ZERO" Foreground="White" FontSize="14" FontWeight="Bold"/><Border Height="1" Background="#FFFFB98A" Margin="0,18,0,18"/><TextBlock Text="FIRMWARE EMULATOR" Foreground="White" FontSize="11"/><TextBlock Text="Windows 10 / 11" Foreground="#FFFFE2D2" FontSize="12" Margin="0,8,0,0"/></StackPanel></Border>
  <Grid Grid.Column="1" Margin="30"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
   <StackPanel><TextBlock Text="Установка Flipper Zero Emulator" FontSize="23" FontWeight="SemiBold"/><TextBlock Text="Установщик в стиле qFlipper" Foreground="#777777" Margin="0,7,0,0"/></StackPanel>
   <StackPanel Grid.Row="1" VerticalAlignment="Center"><TextBlock Text="Папка установки" FontSize="13" FontWeight="SemiBold"/><DockPanel Margin="0,8,0,0"><TextBox Name="PathBox" Height="34" Padding="8" VerticalContentAlignment="Center"/><Button Name="Browse" Content="Обзор…" Margin="8,0,0,0" Padding="12,4"/></DockPanel><TextBlock Name="Status" Text="Momentum включён в пакет и будет выбран при первом запуске." TextWrapping="Wrap" Foreground="#666666" Margin="0,14,0,0"/><ProgressBar Name="Progress" Height="5" Margin="0,14,0,0" Visibility="Collapsed" IsIndeterminate="True"/></StackPanel>
   <DockPanel Grid.Row="2"><TextBlock Name="Foot" Text="FlipperEmu · установка для текущего пользователя" Foreground="#888888" VerticalAlignment="Center"/><StackPanel Orientation="Horizontal" HorizontalAlignment="Right"><Button Name="Cancel" Content="Отмена" Padding="17,8" Margin="0,0,8,0"/><Button Name="Install" Content="Установить" Padding="20,8" Background="#F36B21" Foreground="White" BorderBrush="#F36B21" FontWeight="SemiBold"/></StackPanel></DockPanel>
  </Grid>
 </Grid>
</Window>
'@
$reader = New-Object System.Xml.XmlNodeReader $xaml
$window = [Windows.Markup.XamlReader]::Load($reader)
$pathBox = $window.FindName('PathBox'); $pathBox.Text = [IO.Path]::GetFullPath($InstallDirectory)
$status = $window.FindName('Status'); $progress = $window.FindName('Progress')
$install = $window.FindName('Install'); $cancel = $window.FindName('Cancel')
$window.FindName('Browse').Add_Click({
    $dialog = New-Object Microsoft.Win32.OpenFileDialog
    $dialog.Title = 'Выберите папку установки (укажите любую папку)'; $dialog.CheckFileExists = $false
    $dialog.FileName = 'Выбрать эту папку'
    if ($dialog.ShowDialog()) { $pathBox.Text = Split-Path $dialog.FileName }
})
$cancel.Add_Click({ $window.Close() })
$install.Add_Click({
    try {
        $install.IsEnabled = $false; $cancel.IsEnabled = $false
        $path = [IO.Path]::GetFullPath($pathBox.Text)
        $status.Text = 'Распаковка файлов…'; $progress.Visibility = 'Visible'; $window.Dispatcher.Invoke([action]{}, 'Background')
        New-Item -ItemType Directory -Force -Path $path | Out-Null
        Expand-Archive -LiteralPath $payload -DestinationPath $path -Force
        $exe = Join-Path $path 'FlipperZeroEmu.exe'
        if (-not (Test-Path -LiteralPath $exe)) { throw 'В архиве отсутствует FlipperZeroEmu.exe.' }
        Copy-Item (Join-Path $PSScriptRoot 'Uninstall.ps1') (Join-Path $path 'Uninstall.ps1') -Force
        $shell = New-Object -ComObject WScript.Shell
        $programs = [Environment]::GetFolderPath('Programs'); $folder = Join-Path $programs 'Flipper Zero Emulator'
        New-Item -ItemType Directory -Force -Path $folder | Out-Null
        foreach ($shortcutPath in @((Join-Path $folder 'Flipper Zero Emulator.lnk'),(Join-Path ([Environment]::GetFolderPath('Desktop')) 'Flipper Zero Emulator.lnk'))) {
            $shortcut = $shell.CreateShortcut($shortcutPath); $shortcut.TargetPath = $exe; $shortcut.WorkingDirectory = $path; $shortcut.Description = 'Flipper Zero Emulator'; $shortcut.Save()
        }
        $key='HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\FlipperZeroEmu'; New-Item -Path $key -Force | Out-Null
        Set-ItemProperty $key DisplayName 'Flipper Zero Emulator'; Set-ItemProperty $key DisplayVersion '0.1.3'; Set-ItemProperty $key Publisher 'FlipperEmu'; Set-ItemProperty $key InstallLocation $path
        Set-ItemProperty $key UninstallString "powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$(Join-Path $path 'Uninstall.ps1')`""
        $progress.Visibility='Collapsed'; $status.Text='Установка завершена. Ярлык добавлен в меню «Пуск» и на рабочий стол.'; $install.Content='Готово'; $install.IsEnabled=$true
        $install.Add_Click({ Start-Process $exe; $window.Close() })
    } catch { $progress.Visibility='Collapsed'; $status.Text=$_.Exception.Message; $install.IsEnabled=$true; $cancel.IsEnabled=$true }
})
$window.ShowDialog() | Out-Null
