param(
  [Parameter(Mandatory = $true)][string]$PdfPath,
  [Parameter(Mandatory = $true)][string]$AiPath,
  [string]$PngPath = "",
  [string]$TiffPath = ""
)

$ErrorActionPreference = "Stop"

function Find-Illustrator {
  $candidates = @(
    $env:ILLUSTRATOR_EXE,
    "E:\ai\Adobe Illustrator 2025\Support Files\Contents\Windows\Illustrator.exe",
    "C:\Program Files\Adobe\Adobe Illustrator 2025\Support Files\Contents\Windows\Illustrator.exe",
    "C:\Program Files\Adobe\Adobe Illustrator 2024\Support Files\Contents\Windows\Illustrator.exe"
  )
  foreach ($c in $candidates) {
    if ($c -and (Test-Path $c)) { return $c }
  }
  try {
    $appPath = (Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\Illustrator.exe")."(default)"
    if ($appPath -and (Test-Path $appPath)) { return $appPath }
  } catch {}
  return $null
}

$exe = Find-Illustrator
if (-not $exe) {
  Write-Output "ILLUSTRATOR_NOT_FOUND"
  exit 2
}

$jsx = Join-Path $PSScriptRoot "illustrator_save.jsx"
$tmp = Join-Path $env:TEMP ("ga_ai_" + [guid]::NewGuid().ToString() + ".jsx")
$pdfJs = ($PdfPath -replace "\\", "/")
$aiJs = ($AiPath -replace "\\", "/")
$pngJs = ($PngPath -replace "\\", "/")
$tiffJs = ($TiffPath -replace "\\", "/")
@"
var GA_PDF = "$pdfJs";
var GA_AI = "$aiJs";
var GA_PNG = "$pngJs";
var GA_TIFF = "$tiffJs";
$.evalFile("$($jsx -replace '\\','/')");
"@ | Set-Content -Path $tmp -Encoding UTF8

try {
  $app = New-Object -ComObject Illustrator.Application
  $app.DoJavaScriptFile($tmp)
  Write-Output "ILLUSTRATOR_OK $AiPath"
} catch {
  Write-Output ("ILLUSTRATOR_COM_FAIL " + $_.Exception.Message)
  Start-Process -FilePath $exe -ArgumentList "-run `"$tmp`"" -Wait
  if (Test-Path $AiPath) {
    Write-Output "ILLUSTRATOR_OK $AiPath"
  } else {
    exit 3
  }
} finally {
  Remove-Item $tmp -ErrorAction SilentlyContinue
}
