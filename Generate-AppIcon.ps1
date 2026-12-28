Add-Type -AssemblyName System.Drawing

$outputPng = Join-Path $PSScriptRoot "app_icon.png"

$bmp = New-Object System.Drawing.Bitmap(64, 64)
$g = [System.Drawing.Graphics]::FromImage($bmp)

try {
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $g.Clear([System.Drawing.Color]::Transparent)

    # Синий скруглённый фон (масштаб x2 от 32x32)
    $bgBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(0, 120, 215))
    $gp = New-Object System.Drawing.Drawing2D.GraphicsPath
    $r = 24 # диаметр скругления (radius 12 * 2)
    $gp.AddArc(2, 2, $r, $r, 180, 90)
    $gp.AddArc(62 - $r, 2, $r, $r, 270, 90)
    $gp.AddArc(62 - $r, 62 - $r, $r, $r, 0, 90)
    $gp.AddArc(2, 62 - $r, $r, $r, 90, 90)
    $gp.CloseFigure()
    $g.FillPath($bgBrush, $gp)

    # Рамка и подставка монитора
    $whitePen = New-Object System.Drawing.Pen([System.Drawing.Color]::White, 4.4)
    $g.DrawRectangle($whitePen, 12, 12, 40, 28)
    $g.DrawLine($whitePen, 32, 40, 32, 50)
    $g.DrawLine($whitePen, 22, 50, 42, 50)

    # Линия свёрнутого окна
    $dashPen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(140, 220, 255), 4.4)
    $g.DrawLine($dashPen, 20, 32, 44, 32)

    # Сохраняем в PNG
    $bmp.Save($outputPng, [System.Drawing.Imaging.ImageFormat]::Png)

    $dashPen.Dispose()
    $whitePen.Dispose()
    $gp.Dispose()
    $bgBrush.Dispose()

    if (Test-Path $outputPng) {
        Write-Host "Success! Saved 64x64 icon to: $outputPng" -ForegroundColor Green
    }
} finally {
    $g.Dispose()
    $bmp.Dispose()
}
