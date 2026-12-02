# tools/build_love.ps1 - Construit build\laventurier.love (archive zip, main.lua a la racine).
# Les chemins internes utilisent "/" : obligatoire pour Android/iOS
# (Compress-Archive de Windows PowerShell 5.1 peut ecrire des "\").
# Usage : tools\build_love.bat   (ou : powershell -File tools\build_love.ps1)
param(
  [string]$Output = "build\laventurier.love"
)
$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $PSScriptRoot
$include = @("main.lua", "conf.lua", "src", "data", "assets")

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$outPath = Join-Path $root $Output
$outDir = Split-Path -Parent $outPath
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
if (Test-Path $outPath) { Remove-Item $outPath }   # ancienne archive generee uniquement

$zip = [System.IO.Compression.ZipFile]::Open($outPath, [System.IO.Compression.ZipArchiveMode]::Create)
$count = 0
try {
  foreach ($item in $include) {
    $path = Join-Path $root $item
    if (-not (Test-Path $path)) { continue }
    if (Test-Path $path -PathType Leaf) {
      $files = @(Get-Item $path)
    } else {
      $files = Get-ChildItem $path -Recurse -File
    }
    foreach ($file in $files) {
      $relative = $file.FullName.Substring($root.Length + 1) -replace '\\', '/'
      [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
        $zip, $file.FullName, $relative, [System.IO.Compression.CompressionLevel]::Optimal) | Out-Null
      $count++
    }
  }
} finally {
  $zip.Dispose()
}
Write-Host "OK : $count fichiers -> $outPath"
