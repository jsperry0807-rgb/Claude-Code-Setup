# Allow script execution for this process only
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force

$openRouterUrl = "https://openrouter.ai"

# --- Logging ---
$logPath = "$env:USERPROFILE\Desktop\setup_$(Get-Date -Format 'yyyyMMdd_HHmmss').log"
try {
    Start-Transcript -Path $logPath -ErrorAction Stop
    Write-Host "Logging to: $logPath" -ForegroundColor DarkGray
} catch {
    Write-Warning "Could not start transcript: $_"
}
$script:logPath = $logPath

# --- Helper: Store API key in encrypted XML file ---
function Set-OpenRouterApiKey {
    param([string]$Key)
    $encryptedFile = "$env:USERPROFILE\.openrouter_key.xml"
    $secureKey = $Key | ConvertTo-SecureString -AsPlainText -Force
    $secureKey | Export-Clixml -Path $encryptedFile -Force
    if (Test-Path $encryptedFile) {
        Write-Host "API key saved encrypted to: $encryptedFile" -ForegroundColor Green
        return $true
    }
    return $false
}

# --- Step 1: Open OpenRouter in default browser ---
try {
    Start-Process $openRouterUrl
    Write-Host "Opened $openRouterUrl in your default browser." -ForegroundColor Green
    Write-Host "After logging in with GitHub, go to: https://openrouter.ai/keys to create an API key." -ForegroundColor Cyan
}
catch {
    Write-Error "Failed to open the URL. Error: $_"
    exit 1
}

# --- Step 2: Prompt for the API key (input is hidden) ---
$secureApiKey = Read-Host -Prompt "`nPaste your OpenRouter API key (CTRL + Shift + V)" -AsSecureString

# Convert SecureString to plain text
$BSTR = [System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($secureApiKey)
$plainApiKey = [System.Runtime.InteropServices.Marshal]::PtrToStringAuto($BSTR)
[System.Runtime.InteropServices.Marshal]::ZeroFreeBSTR($BSTR)

if ([string]::IsNullOrWhiteSpace($plainApiKey)) {
    Write-Error "No API key entered. Exiting."
    exit 1
}

# Mask for display
$masked = if ($plainApiKey.Length -le 8) {
    '*' * $plainApiKey.Length
}
else {
    $plainApiKey.Substring(0, 4) + '...' + $plainApiKey.Substring($plainApiKey.Length - 4)
}
Write-Host "`nAPI key received: $masked" -ForegroundColor Green

# --- Store API key securely ---
if (-not (Set-OpenRouterApiKey -Key $plainApiKey)) {
    Write-Error "Could not store API key. Exiting."
    exit 1
}

# --- Step 3: Configure PowerShell profile with environment variables ---
$profilePath = $PROFILE
$profileDir = Split-Path $profilePath -Parent
if (-not (Test-Path $profileDir)) {
    New-Item -ItemType Directory -Path $profileDir -Force | Out-Null
    Write-Host "Created profile directory: $profileDir" -ForegroundColor Yellow
}

# Profile script block that loads key from encrypted file
$envBlock = @"

# === OpenRouter configuration (added by setup script on $(Get-Date)) ===
`$encryptedKeyFile = "`$env:USERPROFILE\.openrouter_key.xml"
if (Test-Path `$encryptedKeyFile) {
    try {
        `$secureKey = Import-Clixml `$encryptedKeyFile
        `$BSTR = [System.Runtime.InteropServices.Marshal]::SecureStringToBSTR(`$secureKey)
        `$env:OPENROUTER_API_KEY = [System.Runtime.InteropServices.Marshal]::PtrToStringAuto(`$BSTR)
        [System.Runtime.InteropServices.Marshal]::ZeroFreeBSTR(`$BSTR)
        `$env:ANTHROPIC_MODEL = "openrouter/free"
        `$env:ANTHROPIC_BASE_URL = "https://openrouter.ai/api"
        `$env:ANTHROPIC_AUTH_TOKEN = `$env:OPENROUTER_API_KEY
        `$env:ANTHROPIC_API_KEY = ""
        Write-Verbose "OpenRouter API key loaded from encrypted file." -Verbose
    } catch {
        Write-Warning "Failed to load OpenRouter API key: `$_"
    }
} else {
    Write-Warning "OpenRouter API key file not found. Please run setup script again."
}
# === End OpenRouter configuration ===

"@

$profileContent = if (Test-Path $profilePath) { Get-Content $profilePath -Raw } else { $null }

if ($profileContent -and $profileContent -match "# === OpenRouter configuration") {
    Write-Warning "OpenRouter configuration already exists in your profile."
    $choice = Read-Host "Replace it with new configuration? (y/n)"
    if ($choice -eq 'y') {
        $newContent = $profileContent -replace "(?s)# === OpenRouter configuration.*?# === End OpenRouter configuration ===\r?\n?", ""
        $newContent = $newContent.TrimEnd()
        Set-Content -Path $profilePath -Value $newContent -NoNewline
        Add-Content -Path $profilePath -Value "`n$envBlock"
        Write-Host "Replaced OpenRouter configuration in your profile." -ForegroundColor Green
    }
    else {
        Write-Host "Keeping existing configuration." -ForegroundColor Yellow
    }
}
else {
    Add-Content -Path $profilePath -Value $envBlock
    Write-Host "Added OpenRouter environment variables to your PowerShell profile." -ForegroundColor Green
}

# --- Step 4: Locate Git Bash dynamically ---
$possiblePaths = @(
    "$env:ProgramFiles\Git\bin\bash.exe",
    "${env:ProgramFiles(x86)}\Git\bin\bash.exe",
    "$env:LocalAppData\Programs\Git\bin\bash.exe",
    "$env:USERPROFILE\AppData\Local\Programs\Git\bin\bash.exe"
)
$gitBashPath = $possiblePaths | Where-Object { Test-Path $_ } | Select-Object -First 1

if ($gitBashPath) {
    [Environment]::SetEnvironmentVariable("CLAUDE_CODE_GIT_BASH_PATH", $gitBashPath, "User")
    Write-Host "`n✅ Environment variable set:" -ForegroundColor Green
    Write-Host "   CLAUDE_CODE_GIT_BASH_PATH = $gitBashPath" -ForegroundColor Cyan
    Write-Host "`nYou may need to restart any open terminals for the change to take effect." -ForegroundColor Yellow
}
else {
    Write-Error "Git Bash not found. Please install Git for Windows (https://git-scm.com/downloads) and then run this script again."
    exit 1
}

# --- Install Bun ---
Write-Host "`nNow installing Bun (JavaScript toolkit)..." -ForegroundColor Magenta
try {
    # Run the official installer
    $installCommand = "powershell -c ""irm bun.sh/install.ps1 | iex"""
    cmd /c $installCommand

    if ($LASTEXITCODE -eq 0) {
        Write-Host "Bun installation completed." -ForegroundColor Green

        # Manually add Bun to PATH for the current session (optional)
        $bunPath = "$env:USERPROFILE\.bun\bin"
        if (Test-Path $bunPath) {
            $env:PATH = "$bunPath;$env:PATH"
            Write-Host "Added Bun to PATH for this session." -ForegroundColor Yellow
        }
    } else {
        Write-Warning "Bun installer exited with code $LASTEXITCODE. You may need to run it manually."
    }
}
catch {
    Write-Error "Bun installation failed: $_"
}

# --- Step 5: Install Claude Code ---
Write-Host "`nNow installing Claude Code from Anthropic..." -ForegroundColor Magenta
try {
    $installScript = Invoke-RestMethod -Uri "https://claude.ai/install.ps1" -ErrorAction Stop
    $installScript | Invoke-Expression
    if ($LASTEXITCODE -ne 0) {
        throw "Installation script exited with code $LASTEXITCODE"
    }
    Write-Host "Claude Code installation completed." -ForegroundColor Green
}
catch {
    Write-Error "Claude Code installation failed: $_"
    exit 1
}

# --- Ensure Claude is in PATH for this session and permanently ---
$userLocalBin = "$env:USERPROFILE\.local\bin"
if (Test-Path $userLocalBin) {
    if ($env:PATH -notlike "*$userLocalBin*") {
        $env:PATH = "$userLocalBin;$env:PATH"
        Write-Host "Added $userLocalBin to PATH for this session." -ForegroundColor Yellow
    }
    $userPath = [Environment]::GetEnvironmentVariable("Path", "User")
    if ($userPath -notlike "*$userLocalBin*") {
        [Environment]::SetEnvironmentVariable("Path", "$userPath;$userLocalBin", "User")
        Write-Host "Added $userLocalBin to your permanent user PATH." -ForegroundColor Green
    }
}
else {
    Write-Warning "$userLocalBin does not exist yet. Claude Code may not be in PATH after restart."
}

# --- Step 6: Install plugins (using cmd /c echo y for all commands) ---
function Invoke-ClaudePluginInstall {
    param(
        [string]$PluginName,
        [switch]$UseMarketplaceAdd
    )
    if ($UseMarketplaceAdd) {
        $cmd = "claude plugin marketplace add $PluginName"
    }
    else {
        $cmd = "claude plugin install $PluginName"
    }
    Write-Host "Running: $cmd" -ForegroundColor DarkGray
    cmd /c "echo y | $cmd"

    if ($LASTEXITCODE -ne 0) {
        Write-Warning "Command exited with code $LASTEXITCODE. You may need to run it manually."
    }
    else {
        Write-Host "Success" -ForegroundColor Green
    }
    
}

$marketplaceUrl = "anthropics/claude-plugins-official"
$existingMarketplaces = claude plugin marketplace list 2>$null
if ($existingMarketplaces -notmatch $marketplaceUrl) {
    Write-Host "Adding marketplace $marketplaceUrl ..."
    Invoke-ClaudePluginInstall -PluginName $marketplaceUrl -UseMarketplaceAdd
}
else {
    Write-Host "Marketplace $marketplaceUrl already added." -ForegroundColor Cyan
}

$plugins = @(
    "context7",
    "playwright",
    "superpowers"
)

foreach ($plugin in $plugins) {
    Write-Host "Installing $plugin ..."
    Invoke-ClaudePluginInstall -PluginName $plugin
}

$marketplaceUrl = "thedotmack/claude-mem"
$existingMarketplaces = claude plugin marketplace list 2>$null
if ($existingMarketplaces -notmatch $marketplaceUrl) {
    Write-Host "Adding marketplace $marketplaceUrl ..."
    Invoke-ClaudePluginInstall -PluginName $marketplaceUrl -UseMarketplaceAdd
}
else {
    Write-Host "Marketplace $marketplaceUrl already added." -ForegroundColor Cyan
}

Write-Host "Installing claude-mem ..."
Invoke-ClaudePluginInstall -PluginName "claude-mem"

Write-Host "All plugins installed." -ForegroundColor Green

# --- Step 7: Cleanup old hook cache if needed ---
$hookCachePath = "$env:USERPROFILE\.claude\plugins\cache\thedotmack"
if (Test-Path $hookCachePath) {
    Write-Host "Cleaning up old hook cache: $hookCachePath" -ForegroundColor Yellow
    Remove-Item -Recurse -Force $hookCachePath -ErrorAction SilentlyContinue
}

# ========== NEW: Update claude-mem settings ==========
Write-Host "`nConfiguring claude-mem with OpenRouter provider and API key..." -ForegroundColor Magenta

$claudeMemSettingsPath = "$env:USERPROFILE\.claude-mem\settings.json"
$claudeMemDir = Split-Path $claudeMemSettingsPath -Parent

# Create directory if missing
if (-not (Test-Path $claudeMemDir)) {
    New-Item -ItemType Directory -Path $claudeMemDir -Force | Out-Null
    Write-Host "Created claude-mem config directory: $claudeMemDir" -ForegroundColor Yellow
}

# Initialize variable
$claudeMemSettings = $null

# Read existing settings (if any)
if (Test-Path $claudeMemSettingsPath) {
    try {
        $claudeMemSettings = Get-Content $claudeMemSettingsPath -Raw | ConvertFrom-Json
        Write-Host "Loaded existing claude-mem settings." -ForegroundColor Cyan
    } catch {
        Write-Warning "Failed to parse existing claude-mem settings. Creating new settings object."
        $claudeMemSettings = $null
    }
}

# If no settings loaded (file missing or parse failed), create empty object
if ($null -eq $claudeMemSettings) {
    $claudeMemSettings = @{} | ConvertTo-Json | ConvertFrom-Json
}

# Add or update the two properties
$claudeMemSettings | Add-Member -NotePropertyName "CLAUDE_MEM_PROVIDER" -NotePropertyValue "openrouter" -Force
$claudeMemSettings | Add-Member -NotePropertyName "CLAUDE_MEM_OPENROUTER_API_KEY" -NotePropertyValue $plainApiKey -Force
$claudeMemSettings | Add-Member -NotePropertyName "CLAUDE_MEM_OPENROUTER_MODEL" -NotePropertyValue "openrouter/free" -Force
$claudeMemSettings | Add-Member -NotePropertyName "CLAUDE_MEM_CONTEXT_SHOW_READ_TOKENS" -NotePropertyValue "true" -Force
$claudeMemSettings | Add-Member -NotePropertyName "CLAUDE_MEM_CONTEXT_SHOW_WORK_TOKENS" -NotePropertyValue "true" -Force
$claudeMemSettings | Add-Member -NotePropertyName "CLAUDE_MEM_CONTEXT_SHOW_SAVINGS_AMOUNT" -NotePropertyValue "true" -Force

# Write back to file with nice indentation
$claudeMemSettingsJson = $claudeMemSettings | ConvertTo-Json -Depth 10
Set-Content -Path $claudeMemSettingsPath -Value $claudeMemSettingsJson -Force
Write-Host "✅ Updated claude-mem settings (provider = openrouter, API key set)." -ForegroundColor Green
# ========== End of new section ==========

# --- Final summary ---
$encryptedKeyFile = "$env:USERPROFILE\.openrouter_key.xml"
Write-Host "`n=== Setup Complete ===" -ForegroundColor White
Write-Host "Next steps:" -ForegroundColor Cyan
Write-Host "1. **Restart PowerShell completely** (close and reopen)."
Write-Host "2. Run 'claude' to start using Claude Code with OpenRouter backend."
Write-Host "3. Inside Claude, type '/plugin list' to verify your plugins are installed."
Write-Host "4. If you encounter any issues, ensure your API key is valid at https://openrouter.ai/keys"
Write-Host "5. The API key is stored encrypted at: $encryptedKeyFile." -ForegroundColor DarkGray

# --- Stop logging ---
if ($script:logPath) {
    Stop-Transcript | Out-Null
}