Add-Type -AssemblyName System.Drawing
$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
function Write-ThreadsIcon([int]$size, [string]$path) {
  $bitmap = [System.Drawing.Bitmap]::new($size, $size)
  $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
  $graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
  $graphics.Clear([System.Drawing.ColorTranslator]::FromHtml('#A54E2B'))
  $graphics.ScaleTransform($size / 40.0, $size / 40.0)
  $pen = [System.Drawing.Pen]::new([System.Drawing.ColorTranslator]::FromHtml('#FFFBF3'), 1.8)
  $pen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
  $pen.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
  $graphics.DrawRectangle($pen, 10, 9, 17, 4)
  $graphics.DrawRectangle($pen, 10, 26, 17, 4)
  $graphics.DrawLine($pen, 13, 13, 13, 26)
  $graphics.DrawLine($pen, 24, 13, 24, 26)
  foreach ($y in @(16,19,22)) { $graphics.DrawLine($pen, 13, $y, 24, ($y - 1)) }
  $graphics.DrawBezier($pen, 24, 22, 35, 22, 27, 33, 34, 30)
  $bitmap.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
  $pen.Dispose(); $graphics.Dispose(); $bitmap.Dispose()
}
foreach ($size in @(192,512)) {
  Write-ThreadsIcon $size (Join-Path $root "web/icons/Icon-${size}.png")
  Write-ThreadsIcon $size (Join-Path $root "web/icons/Icon-maskable-${size}.png")
}
Write-ThreadsIcon 48 (Join-Path $root 'web/favicon.png')
