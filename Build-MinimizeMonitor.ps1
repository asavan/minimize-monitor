Add-Type -AssemblyName System.Drawing

$sourceCs  = Join-Path $PSScriptRoot "MinimizeMonitor.cs"
$customPng = Join-Path $PSScriptRoot "app_icon.png"
$customIco = Join-Path $PSScriptRoot "app_icon.ico"
$tempIco   = Join-Path $PSScriptRoot "temp_app_icon.ico"
$outputExe = Join-Path $PSScriptRoot "MinimizeMonitor.exe"

if (-not (Test-Path $sourceCs)) {
    Write-Host "Error: Source file not found: $sourceCs" -ForegroundColor Red
    exit 1
}

function Save-BitmapAsIco {
    param(
        [System.Drawing.Bitmap]$Bitmap,
        [string]$OutPath
    )

    $pngStream = New-Object System.IO.MemoryStream
    $Bitmap.Save($pngStream, [System.Drawing.Imaging.ImageFormat]::Png)
    $pngBytes = $pngStream.ToArray()

    $w = if ($Bitmap.Width -ge 256) { 0 } else { [byte]$Bitmap.Width }
    $h = if ($Bitmap.Height -ge 256) { 0 } else { [byte]$Bitmap.Height }

    $fs = [System.IO.File]::Create($OutPath)
    $bw = New-Object System.IO.BinaryWriter($fs)
    $bw.Write([uint16]0)
    $bw.Write([uint16]1)
    $bw.Write([uint16]1)
    $bw.Write([byte]$w)
    $bw.Write([byte]$h)
    $bw.Write([byte]0)
    $bw.Write([byte]0)
    $bw.Write([uint16]1)
    $bw.Write([uint16]32)
    $bw.Write([uint32]$pngBytes.Length)
    $bw.Write([uint32]22)
    $bw.Write($pngBytes)

    $bw.Close()
    $fs.Close()
    $pngStream.Dispose()
}

function Convert-PngToIco {
    param(
        [string]$PngPath,
        [string]$OutPath
    )

    $srcImg = [System.Drawing.Image]::FromFile($PngPath)
    try {
        $bmp = New-Object System.Drawing.Bitmap(32, 32)
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        try {
            $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
            $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
            $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
            $g.Clear([System.Drawing.Color]::Transparent)
            $g.DrawImage($srcImg, 0, 0, 32, 32)

            Save-BitmapAsIco -Bitmap $bmp -OutPath $OutPath
        } finally {
            $g.Dispose()
            $bmp.Dispose()
        }
    } finally {
        $srcImg.Dispose()
    }
}

function New-DefaultMonitorIco {
    param([string]$OutPath)

    $bmp = New-Object System.Drawing.Bitmap(32, 32)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    try {
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $g.Clear([System.Drawing.Color]::Transparent)

        $bgBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(0, 120, 215))
        $gp = New-Object System.Drawing.Drawing2D.GraphicsPath
        $r = 12
        $gp.AddArc(1, 1, $r, $r, 180, 90)
        $gp.AddArc(31 - $r, 1, $r, $r, 270, 90)
        $gp.AddArc(31 - $r, 31 - $r, $r, $r, 0, 90)
        $gp.AddArc(1, 31 - $r, $r, $r, 90, 90)
        $gp.CloseFigure()
        $g.FillPath($bgBrush, $gp)

        $whitePen = New-Object System.Drawing.Pen([System.Drawing.Color]::White, 2.2)
        $g.DrawRectangle($whitePen, 6, 6, 20, 14)
        $g.DrawLine($whitePen, 16, 20, 16, 25)
        $g.DrawLine($whitePen, 11, 25, 21, 25)

        $dashPen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(140, 220, 255), 2.2)
        $g.DrawLine($dashPen, 10, 16, 22, 16)

        Save-BitmapAsIco -Bitmap $bmp -OutPath $OutPath

        $dashPen.Dispose()
        $whitePen.Dispose()
        $gp.Dispose()
        $bgBrush.Dispose()
    } finally {
        $g.Dispose()
        $bmp.Dispose()
    }
}

if (Test-Path $outputExe) {
    try {
        Remove-Item $outputExe -Force -ErrorAction Stop
    } catch {
        Write-Host "Error: $outputExe is locked! Close the running app from the system tray (Exit) first." -ForegroundColor Red
        exit 1
    }
}

$iconToUse = $null
$iconSourceLabel = ""

try {
    if (Test-Path $customPng) {
        Convert-PngToIco -PngPath $customPng -OutPath $tempIco
        $iconToUse = $tempIco
        $iconSourceLabel = "custom PNG (app_icon.png)"
    } elseif (Test-Path $customIco) {
        $iconToUse = $customIco
        $iconSourceLabel = "custom ICO (app_icon.ico)"
    } else {
        New-DefaultMonitorIco -OutPath $tempIco
        $iconToUse = $tempIco
        $iconSourceLabel = "built-in generated icon"
    }

    $compilerParams = New-Object System.CodeDom.Compiler.CompilerParameters
    $compilerParams.GenerateExecutable = $true
    $compilerParams.OutputAssembly = $outputExe
    $compilerParams.CompilerOptions = "/target:winexe /optimize /win32icon:`"$iconToUse`""
    $compilerParams.ReferencedAssemblies.AddRange(@("System.dll", "System.Core.dll", "System.Drawing.dll", "System.Windows.Forms.dll"))

    $provider = New-Object Microsoft.CSharp.CSharpCodeProvider
    $results = $provider.CompileAssemblyFromFile($compilerParams, @($sourceCs))

    if ($results.Errors.HasErrors) {
        Write-Host "Compilation error:" -ForegroundColor Red
        foreach ($err in $results.Errors) {
            Write-Host "$($err.FileName)($($err.Line)): $($err.ErrorText)" -ForegroundColor Yellow
        }
    } elseif (Test-Path $outputExe) {
        Write-Host "Success! Built $outputExe from MinimizeMonitor.cs using $iconSourceLabel." -ForegroundColor Green
    }
} catch {
    Write-Host "Error:" -ForegroundColor Red
    Write-Host $_.Exception.Message -ForegroundColor Yellow
} finally {
    if (Test-Path $tempIco) {
        Remove-Item $tempIco -Force -ErrorAction SilentlyContinue
    }
}
