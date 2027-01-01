$ErrorActionPreference = "Stop"

$projectRoot = Split-Path -Parent $PSScriptRoot
$webDist = Join-Path $projectRoot "web-dist"
New-Item -ItemType Directory -Force -Path $webDist | Out-Null
Copy-Item -LiteralPath (Join-Path $projectRoot "app.html") -Destination (Join-Path $webDist "index.html") -Force
Copy-Item -LiteralPath (Join-Path $projectRoot "manifest.json") -Destination (Join-Path $webDist "manifest.json") -Force
