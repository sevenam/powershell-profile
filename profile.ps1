Set-Alias touch ni
Set-Alias grep sls
Set-Alias hist Get-History
Set-Alias histall Get-FullHistory
Set-Alias newguid New-Guid
Set-Alias killps KillProcess
Set-Alias kill KillProcess
Set-Alias dotnetversion dotnetversions
Set-Alias dotnetsdks dotnetversions
# Test connection example: test-connection google.com -TcpPort 80
Set-Alias nc Test-Connection
Set-Alias test-port Test-Connection
Set-Alias codei "C:\Users\$env:USERNAME\AppData\Local\Programs\Microsoft VS Code Insiders\Code - Insiders.exe"
Set-Alias echopath Print-Path
Set-Alias echo-path Print-Path
Set-Alias path Print-Path
Set-Alias printpath Print-Path
Set-Alias listpath Print-Path
Set-Alias listenvs Print-Envs
Set-Alias printenvs Print-Envs
Set-Alias envs Print-Envs
Set-Alias echoenvs Print-Envs
Set-Alias echo-envs Print-Envs
Set-Alias fzfrg fzfgrep
Set-Alias edit editprofile
Set-Alias lg lazygit
Set-Alias scaleui Set-UiScaling
Set-Alias sui Set-UiScaling
Set-Alias z zoxide
Set-Alias gittree Git-Tree
Set-Alias gitlog Git-Tree
Set-Alias cpt copilot
Set-Alias wget wget2

# Use dropdown for command history:
# Set-PSReadLineOption -PredictionView ListView

# Remove default aliases to avoid conflicts
Remove-Item Alias:cd -ErrorAction SilentlyContinue
Remove-Item Alias:rmdir -Force -ErrorAction SilentlyContinue

# ensure user and machine path are combined correctly
$env:Path = [System.Environment]::GetEnvironmentVariable("Path","User") + ";" + [System.Environment]::GetEnvironmentVariable("Path","Machine")

# oh-my-posh init pwsh --config "$env:POSH_THEMES_PATH\atomic.omp.json" | Invoke-Expression
starship init powershell | Invoke-Expression
zoxide init powershell | Out-String | Invoke-Expression

function pydebug {
    param([string]$File = "")
    if ($File) {
        Write-Host "debugpy listening on port 5678, waiting for client to attach..."
        python -Xfrozen_modules=off -m debugpy --listen 5678 --wait-for-client $File
    } else {
        $pythonCmd = @"
print("Initializing debugpy...")
import debugpy
debugpy.listen(('0.0.0.0', 5678))
print('debugpy listening on port 5678, waiting for client to attach...')
debugpy.wait_for_client()
print("Client connected! Debugging can start.")
"@
        python -i -c "$pythonCmd"
    }
}

function rmdir {
    Remove-Item -Recurse -Force @args
}

function awake {
    # PowerToys AwakeMode: 0 = off, 1 = indefinite, 2 = timed, 3 = until expiry.
    $awakeSettings = "$env:LOCALAPPDATA\Microsoft\PowerToys\Awake\settings.json"
    $generalSettings = "$env:LOCALAPPDATA\Microsoft\PowerToys\settings.json"

    if (-not (Test-Path $awakeSettings)) {
        Write-Host "Awake settings file not found at: $awakeSettings" -ForegroundColor Red
        return
    }

    $settings = Get-Content $awakeSettings -Raw | ConvertFrom-Json

    # The module process survives mode 0, so its absence means PowerToys is down or the
    # module is disabled - either way nothing is being kept awake, whatever mode says.
    $moduleRunning = [bool](Get-Process PowerToys.Awake -ErrorAction SilentlyContinue)
    $isActive = $moduleRunning -and $settings.properties.mode -ne 0

    # keepDisplayOn is independent of the mode, so it can't be part of the on/off test.
    if ($isActive) {
        $settings.properties.mode = 0
        Write-Host "Awake is ON. Turning OFF..." -ForegroundColor Yellow
    } else {
        $settings.properties.mode = 1
        $settings.properties.keepDisplayOn = $true
        Write-Host "Awake is OFF. Turning ON (indefinite, display stays on)..." -ForegroundColor Green
    }

    # Single BOM-less write; PowerToys watches this file and would react to a partial one.
    $json = $settings | ConvertTo-Json -Depth 10
    [System.IO.File]::WriteAllText($awakeSettings, $json, [System.Text.UTF8Encoding]::new($false))

    if ($settings.properties.mode -eq 0) { return }

    # Write settings before launching so the module reads the wanted mode on startup.
    if (Test-Path $generalSettings) {
        $general = Get-Content $generalSettings -Raw | ConvertFrom-Json
        if (-not $general.enabled.Awake) {
            $general.enabled.Awake = $true
            $generalJson = $general | ConvertTo-Json -Depth 10
            [System.IO.File]::WriteAllText($generalSettings, $generalJson, [System.Text.UTF8Encoding]::new($false))
            Write-Host "Awake module was disabled - enabled it." -ForegroundColor DarkCyan
        }
    }

    if (Get-Process PowerToys -ErrorAction SilentlyContinue) { return }

    $runner = @(
        "$env:LOCALAPPDATA\PowerToys\PowerToys.exe",
        "$env:ProgramFiles\PowerToys\PowerToys.exe",
        "${env:ProgramFiles(x86)}\PowerToys\PowerToys.exe"
    ) | Where-Object { Test-Path $_ } | Select-Object -First 1

    if (-not $runner) {
        Write-Host "PowerToys isn't running and PowerToys.exe wasn't found - Awake won't take effect." -ForegroundColor Red
        return
    }

    Start-Process $runner
    Write-Host "PowerToys wasn't running - started it." -ForegroundColor DarkCyan
}

function ff($pattern) {
    # Get-ChildItem -Recurse -Filter "*$pattern*"
    gci -r -filter "*$pattern*"
}

function katt {
    bat -p @args
}

function cd {
    try {
        z @args
    } catch {
        Set-Location @args
    }
}

function editprofile {
    code $PROFILE.CurrentUserAllHosts
}

function §§ {
    Invoke-History (Get-History -Count 1)
}

function Get-FullHistory {
    Get-Content (Get-PSReadlineOption).HistorySavePath
}

function § {
    param([string]$Pattern)
    if ($Pattern -match '^\d+$') {
        Invoke-History $Pattern
    } else {
        $histPath = (Get-PSReadlineOption).HistorySavePath
        if (-not $histPath -or -not (Test-Path $histPath)) {
            Write-Host "History file not found: $histPath" -ForegroundColor Red
            return
        }
        $command = Get-Content $histPath |
            Where-Object { $_ -like "$Pattern*" -and $_ -notlike "§*" } |
            Select-Object -Last 1
        if ($command) {
            Write-Host "Running: $command" -ForegroundColor DarkCyan
            Invoke-Expression $command
        } else {
            Write-Host "Cannot locate history for: $Pattern" -ForegroundColor Red
        }
    }
}

function fzfgrep {
    param (
        [string]$query
    )

    $rg_prefix = "rg --files-with-matches"
    $file = fzf --sort --preview "rg --pretty --context 5 {q} {}" --phony -q $query --bind "change:reload:$rg_prefix {q}" --preview-window="70%:wrap"

    if ($file) {
        Start-Process $file
    }
}

function fzfp {
    fzf --preview "powershell -c Get-Content -Path {}"
}

function fzfv {
    fzf --preview "powershell -c Get-Content -Path {}" --bind "enter:execute(nvim {})"
}

function fzfc {
    fzf --preview "powershell -c Get-Content -Path {}" --bind "enter:execute(code {})"
}

function Print-Envs {
    dir env:
}

function Print-Path {
    $env:Path -split ';'
}

function dotnetversions {
    dotnet --list-sdks
}

function Git-Tree {
    git log --graph --all --color=always --decorate --pretty=medium
}

function watch {
    param (
        [Parameter(ValueFromRemainingArguments = $true)]
        [string[]]$Args
    )

    if ($Args.Count -eq 0) {
        Write-Host "Usage: watch <command> [args ...] <interval>"
        return
    }

    $lastArg = $Args[-1]
    if ($lastArg -as [int]) {
        $Interval = [int]$lastArg
        $Command = $Args[0..($Args.Count - 2)] -join ' '
    } else {
        $Interval = 2
        $Command = $Args -join ' '
    }

    $iteration = 0
    while ($true) {
        $iteration++
        $dots = "." * $iteration
        $output = Invoke-Expression $Command
        if ($output) {
            $iteration = 0
            Clear-Host
            Write-Host "Current Date and Time: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')" -ForegroundColor DarkCyan
            Write-Output $output
        } else {
            Clear-Host
            Write-Host "Current Date and Time: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')" -ForegroundColor DarkCyan
            Write-Output "No output from command$dots"
        }
        Start-Sleep -Seconds $Interval
    }
}

function goto {
    param($directory)
    if ($directory -eq "jotta") {
        Set-Location "C:\Users\$env:USERNAME\Jottacloud"
    } elseif ($directory -eq "git") {
        Set-Location "C:\git"
    } elseif ($directory -eq "notes") {
        Set-Location "C:\Users\$env:USERNAME\Jottacloud\notes"
    } else {
        Set-Location $directory
    }
}

function KillProcess {
    param($processNameOrId)
    
    # Check if input is numeric (process ID)
    if ($processNameOrId -match '^\d+$') {
        Stop-Process -Id $processNameOrId -Force
    } else {
        Stop-Process -Name $processNameOrId -Force
    }
}

function New-Guid {
    [guid]::NewGuid().ToString()
}

function petrel2022 {
    Start-Process -FilePath "C:\BuildAgentSoftware\Petrel 2022.1 x64\Petrel.exe"
}

function petrel2023 {
    Start-Process -FilePath "C:\BuildAgentSoftware\Petrel 2023.1 x64\Petrel.exe"
}

function petrel2024 {
    Start-Process -FilePath "C:\BuildAgentSoftware\Petrel 2024.1 x64\Petrel.exe"
}

function petrel2026 {
    Start-Process -FilePath "C:\BuildAgentSoftware\Petrel 2026.1 x64\Petrel.exe"
}

function authdb {
    sqlite3 "C:\Users\$env:USERNAME\.cegal-keystone\auth.db" "SELECT * FROM client_tokens;"
}

function DecodeJwt {
    param(
         [Parameter(Mandatory, ValueFromPipeline, Position = 0)]
        [string]$Token
    )
     process {
    $Token = $Token.Trim()
    if (-not $Token) { return }

     $parts = $Token.Split('.')
     if ($parts.Count -lt 2) {
         Write-Error "Not a valid JWT token"
         return
     }

     function ConvertFrom-Base64Url([string]$b64) {
         $padded = $b64.Replace('-', '+').Replace('_', '/')
         switch ($padded.Length % 4) {
             2 { $padded += '==' }
             3 { $padded += '=' }
         }
         [System.Text.Encoding]::UTF8.GetString([System.Convert]::FromBase64String($padded))
     }
     $header  = ConvertFrom-Base64Url $parts[0] | ConvertFrom-Json
     $payload = ConvertFrom-Base64Url $parts[1] | ConvertFrom-Json

    # Convert Unix timestamps to readable dates
    foreach ($prop in @('exp', 'iat', 'nbf')) {
        if ($payload.$prop) {
            $payload | Add-Member -NotePropertyName "${prop}_utc" `
            -NotePropertyValue ([DateTimeOffset]::FromUnixTimeSeconds($payload.$prop).UtcDateTime.ToString('o')) `
            -Force
        }
    }
    Write-Host "`n=== Header ===" -ForegroundColor Cyan
    $header | ConvertTo-Json -Depth 10
    Write-Host "`n=== Payload ===" -ForegroundColor Cyan
    $payload | ConvertTo-Json -Depth 10
    } # end process
}

function Set-UiScaling {
    param($percentage)
    $scaling = switch ($percentage) {
        100 { 0 }
        125 { 1 }
        150 { 2 }
        175 { 3 }
        200 { 4 }
        default { throw "Unsupported scaling percentage. Please use one of the following: 100, 125, 150, 175, 200." }
    }
    # get the monitors registry keys and list them:
    # $baseRegistryPath = "HKCU:\Control Panel\Desktop\PerMonitorSettings"
    # $subKeys = Get-ChildItem -Path $baseRegistryPath
    # Write-Host $subKeys

    $registryMonitorPath = "HKCU:\Control Panel\Desktop\PerMonitorSettings\GSM774E403NTGYEP279_03_07E8_4A^42EA6365E0D36F1D9DD7B742F0AF9200"
    Set-ItemProperty -Path $registryMonitorPath -Name "DpiValue" -Value $scaling -Type DWord
    Write-Output "Scaling for monitor LG-38WN95CP-W set to $scaling ($percentage%)."

    Add-Type @"
    using System;
    using System.Runtime.InteropServices;
    public class DisplaySettings {
        [DllImport("user32.dll")]
        public static extern bool EnumDisplaySettings(string deviceName, int modeNum, ref DEVMODE devMode);
        [DllImport("user32.dll")]
        public static extern int ChangeDisplaySettings(ref DEVMODE devMode, int flags);

        [StructLayout(LayoutKind.Sequential)]
        public struct DEVMODE {
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)]
            public string dmDeviceName;
            public short dmSpecVersion;
            public short dmDriverVersion;
            public short dmSize;
            public short dmDriverExtra;
            public int dmFields;
            public int dmPositionX;
            public int dmPositionY;
            public int dmDisplayOrientation;
            public int dmDisplayFixedOutput;
            public short dmColor;
            public short dmDuplex;
            public short dmYResolution;
            public short dmTTOption;
            public short dmCollate;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)]
            public string dmFormName;
            public short dmLogPixels;
            public int dmBitsPerPel;
            public int dmPelsWidth;
            public int dmPelsHeight;
            public int dmDisplayFlags;
            public int dmDisplayFrequency;
            public int dmICMMethod;
            public int dmICMIntent;
            public int dmMediaType;
            public int dmDitherType;
            public int dmReserved1;
            public int dmReserved2;
            public int dmPanningWidth;
            public int dmPanningHeight;
        }

        public static void UpdateScreenSettings() {
            DEVMODE devMode = new DEVMODE();
            devMode.dmSize = (short)Marshal.SizeOf(typeof(DEVMODE));
            EnumDisplaySettings(null, -1, ref devMode);
            ChangeDisplaySettings(ref devMode, 0);
        }
    }
"@

    [DisplaySettings]::UpdateScreenSettings()
}
