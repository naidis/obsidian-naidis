#Requires -Version 5.1
Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$Repo = "naidis/release"
$PluginId = "naidis"
$Files = @("main.js", "manifest.json", "styles.css")

Write-Host "🔍 Finding Obsidian vaults..." -ForegroundColor Cyan

# Detect Obsidian config path
$ObsidianConfig = Join-Path $env:APPDATA "obsidian\obsidian.json"

if (-not (Test-Path $ObsidianConfig)) {
    Write-Host "❌ Obsidian config not found. Is Obsidian installed?" -ForegroundColor Red
    Write-Host "   You can specify vault path directly:"
    Write-Host "   .\install.ps1 -VaultPath 'C:\path\to\vault'"
    exit 1
}

# Parse vault paths from config
$Config = Get-Content $ObsidianConfig -Raw | ConvertFrom-Json
$Vaults = @()
foreach ($v in $Config.vaults.PSObject.Properties) {
    $p = $v.Value.path
    if ($p -and (Test-Path $p -PathType Container)) {
        $Vaults += $p
    }
}

# Handle vault selection
if ($args.Count -ge 1) {
    $VaultPath = $args[0]
} elseif ($Vaults.Count -eq 0) {
    Write-Host "❌ No vaults found. Specify vault path:" -ForegroundColor Red
    Write-Host "   .\install.ps1 'C:\path\to\vault'"
    exit 1
} elseif ($Vaults.Count -eq 1) {
    $VaultPath = $Vaults[0]
    Write-Host "   Found: $VaultPath"
} else {
    Write-Host "Multiple vaults found:"
    for ($i = 0; $i -lt $Vaults.Count; $i++) {
        Write-Host "  [$($i + 1)] $($Vaults[$i])"
    }
    $choice = Read-Host "Select vault [1]"
    if ([string]::IsNullOrWhiteSpace($choice)) { $choice = "1" }
    $VaultPath = $Vaults[[int]$choice - 1]
}

$ObsidianDir = Join-Path $VaultPath ".obsidian"
if (-not (Test-Path $ObsidianDir)) {
    Write-Host "❌ Not an Obsidian vault (no .obsidian dir): $VaultPath" -ForegroundColor Red
    exit 1
}

$PluginDir = Join-Path $ObsidianDir "plugins\$PluginId"

Write-Host "📦 Installing Naidis to: $PluginDir" -ForegroundColor Cyan

# Get latest release tag
$ReleaseUrl = "https://api.github.com/repos/$Repo/releases/latest"
$Release = Invoke-RestMethod -Uri $ReleaseUrl -Headers @{ "User-Agent" = "naidis-installer" }
$Version = $Release.tag_name

Write-Host "⬇️  Downloading ${Version}..." -ForegroundColor Cyan

# Create plugin directory
New-Item -ItemType Directory -Path $PluginDir -Force | Out-Null

# Download files
foreach ($file in $Files) {
    $url = "https://github.com/$Repo/releases/download/$Version/$file"
    $dest = Join-Path $PluginDir $file
    Invoke-WebRequest -Uri $url -OutFile $dest -UseBasicParsing
    Write-Host "   ✓ $file" -ForegroundColor Green
}

# Enable plugin in community-plugins.json
$CommunityPlugins = Join-Path $ObsidianDir "community-plugins.json"
if (Test-Path $CommunityPlugins) {
    $plugins = Get-Content $CommunityPlugins -Raw | ConvertFrom-Json
} else {
    $plugins = @()
}

if ($plugins -notcontains $PluginId) {
    $plugins += $PluginId
    $plugins | ConvertTo-Json | Set-Content $CommunityPlugins -Encoding UTF8
    Write-Host "   ✓ Plugin registered" -ForegroundColor Green
} else {
    Write-Host "   ✓ Plugin already registered" -ForegroundColor Green
}

Write-Host ""
Write-Host "✅ Naidis ${Version} installed!" -ForegroundColor Green
Write-Host "   Restart Obsidian to activate the plugin."
