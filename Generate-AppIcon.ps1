param(
    [int]$Scale = 1
)

Add-Type -AssemblyName System.Drawing

$outputPng = Join-Path $PSScriptRoot "app_icon.png"

$size = 32 * $Scale
$bmp = New-Object System.Drawing.Bitmap($size, $size)
$g = [System.Drawing.Graphics]::FromImage($bmp)

try {
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $g.Clear([System.Drawing.Color]::Transparent)

    # Масштабируем всю систему координат и толщину линий одним вызовом
    $g.ScaleTransform($Scale, $Scale)

    # Синий скруглённый фон (в базовых координатах 32x32)
    $bgBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(0, 120, 215))
    $gp = New-Object System.Drawing.Drawing2D.GraphicsPath
    $r = 12 # диаметр скругления (radius 6 * 2)
    $gp.AddArc(1, 1, $r, $r, 180, 90)
    $gp.AddArc(31 - $r, 1, $r, $r, 270, 90)
    $gp.AddArc(31 - $r, 31 - $r, $r, $r, 0, 90)
    $gp.AddArc(1, 31 - $r, $r, $r, 90, 90)
    $gp.CloseFigure()
    $g.FillPath($bgBrush, $gp)

    # Рамка и подставка монитора
    $whitePen = New-Object System.Drawing.Pen([System.Drawing.Color]::White, 2.2)
    $g.DrawRectangle($whitePen, 6, 6, 20, 14)
    $g.DrawLine($whitePen, 16, 20, 16, 25)
    $g.DrawLine($whitePen, 11, 25, 21, 25)

    # Линия свёрнутого окна
    $dashPen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(140, 220, 255), 2.2)
    $g.DrawLine($dashPen, 10, 16, 22, 16)

    # Сохраняем в PNG
    $bmp.Save($outputPng, [System.Drawing.Imaging.ImageFormat]::Png)

    $dashPen.Dispose()
    $whitePen.Dispose()
    $gp.Dispose()
    $bgBrush.Dispose()

    if (Test-Path $outputPng) {
        Write-Host "Success! Saved ${size}x${size} icon (Scale = $Scale) to: $outputPng" -ForegroundColor Green
    }
} finally {
    $g.Dispose()
    $bmp.Dispose()
}
