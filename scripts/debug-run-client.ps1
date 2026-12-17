# Debug helper: start the built client with stdout/stderr captured, wait, then screenshot the screen.
param([string]$Exe = 'C:\jkr\vendor\rustdesk\flutter\build\windows\x64\runner\Release\rustdesk.exe', [int]$Wait = 15)
Add-Type -AssemblyName System.Drawing, System.Windows.Forms
$out = Join-Path $PSScriptRoot 'debug-run'
New-Item -ItemType Directory -Force $out | Out-Null
Get-Process rustdesk, JustKeep -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep 2
$p = Start-Process $Exe -PassThru -RedirectStandardOutput "$out\stdout.txt" -RedirectStandardError "$out\stderr.txt"
Start-Sleep $Wait
$b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
$bmp = New-Object System.Drawing.Bitmap $b.Width, $b.Height
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.CopyFromScreen($b.Location, [System.Drawing.Point]::Empty, $b.Size)
$bmp.Save("$out\screen.png", [System.Drawing.Imaging.ImageFormat]::Png)
"pid $($p.Id) exited=$($p.HasExited)"
