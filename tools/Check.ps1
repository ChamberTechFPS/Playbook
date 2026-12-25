#Requires -Version 5.1
# Runs the checks from .github/workflows/check.yml on this PC. Read-only apart
# from .tools/, where a pinned portable Python is kept if none is installed.
#
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/Check.ps1
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$Repo = Split-Path $PSScriptRoot
$PythonVersion = '3.12.10'
$PythonSha256 = '4acbed6dd1c744b0376e3b1cf57ce906f9dc9e95e68824584c8099a63025a3c3'

function Invoke-Native([string]$File, [string[]]$Arguments) {
    # With 'Stop', Windows PowerShell 5.1 turns redirected stderr into a
    # terminating error, so judge by exit code instead.
    $ErrorActionPreference = 'Continue'
    $global:LASTEXITCODE = 1
    $output = @(& $File @Arguments 2>&1 | ForEach-Object {
        if ($_ -is [Management.Automation.ErrorRecord]) { $_.Exception.Message } else { "$_" }
    })
    [pscustomobject]@{ ExitCode = $LASTEXITCODE; Output = $output }
}

function Test-Python([string]$File) {
    # Runs it: the Microsoft Store stub is on PATH as python.exe but only prints a hint.
    try { $probe = Invoke-Native $File @('--version') } catch { return $false }
    $probe.ExitCode -eq 0 -and "$($probe.Output)" -match '^Python 3\.(\d+)' -and [int]$Matches[1] -ge 9
}

function Get-Python {
    $dir = Join-Path $Repo ".tools\python-$PythonVersion"
    $local = Join-Path $dir 'python.exe'
    foreach ($candidate in 'python', 'python3', 'py', $local) {
        if ((Get-Command $candidate -ErrorAction SilentlyContinue) -and (Test-Python $candidate)) { return $candidate }
    }

    # Work in a temporary folder and move it into place last, so an interrupted
    # run cannot leave a half-extracted Python behind.
    $url = "https://www.python.org/ftp/python/$PythonVersion/python-$PythonVersion-embed-amd64.zip"
    Write-Host "No Python found. Downloading $url"
    $temp = Join-Path $Repo ".tools\tmp-$PID"
    try {
        [void](New-Item -ItemType Directory -Force $temp)
        $zip = Join-Path $temp 'python.zip'
        $ProgressPreference = 'SilentlyContinue'
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        Invoke-WebRequest $url -OutFile $zip -UseBasicParsing
        $hash = (Get-FileHash $zip -Algorithm SHA256).Hash
        if ($hash -ne $PythonSha256) { throw "Python download refused: SHA256 is $hash, expected $PythonSha256" }
        Expand-Archive $zip (Join-Path $temp 'python')
        if (Test-Path $dir) { Remove-Item $dir -Recurse -Force }
        Move-Item (Join-Path $temp 'python') $dir
    } finally {
        if (Test-Path $temp) { Remove-Item $temp -Recurse -Force }
    }
    if (!(Test-Python $local)) { throw "$local does not run" }
    return $local
}

$python = Get-Python
$checks = @(
    @('playbook.conf and tasks', $python, @("$Repo\tools\validate_playbook_conf.py")),
    @('verification manifest', $python, @("$Repo\tools\generate_verification_manifest.py", '--check')),
    # A child process, because the test changes location and defines functions.
    @('PowerShell tests', 'powershell.exe', @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "$Repo\tests\Test-Playbook.ps1"))
)
$failed = 0
foreach ($check in $checks) {
    $result = Invoke-Native $check[1] $check[2]
    if ($result.ExitCode -eq 0) {
        Write-Output "PASS  $($check[0])"
    } else {
        $failed++
        Write-Output "FAIL  $($check[0]) (exit $($result.ExitCode))"
        $result.Output | ForEach-Object { Write-Output "      $_" }
    }
}
exit [int]($failed -gt 0)
