# Serves the WiFiMerger website locally on http://localhost:4173
param([int]$Port = 4173)
Set-Location $PSScriptRoot
Write-Host "Serving WiFiMerger website at http://localhost:$Port/"
python -m http.server $Port
