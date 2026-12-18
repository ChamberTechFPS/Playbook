#Requires -Version 5.1
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Set-Location (Split-Path $PSScriptRoot)
foreach ($script in Get-ChildItem Configuration,Executables,PostInstall,tests -Filter *.ps1 -Recurse) {
    $errors = $null
    [void][Management.Automation.Language.Parser]::ParseFile($script.FullName,[ref]$null,[ref]$errors)
    if ($errors) { throw "$script $errors" }
}
$ids = @{}
foreach ($file in Get-ChildItem 'PostInstall/Drivers/NVIDIA/Nvidia Settings/*.nip') {
    $xml = New-Object Xml.XmlDocument
    $xml.Load($file.FullName)
    $settings = @($xml.ArrayOfProfile.Profile.Settings.ProfileSetting)
    if (!$settings.Count) { throw "Empty profile $file" }
    foreach ($item in $settings) {
        if ($ids.ContainsKey($item.SettingID)) { throw "Overlapping profile setting $($item.SettingID)" }
        $ids[$item.SettingID] = $file.Name
    }
}
$manifest = Get-Content PostInstall/Verify/verification-manifest.json -Raw | ConvertFrom-Json
$finalize = Get-Content Configuration/Tasks/10-finalize.yml -Raw
foreach ($item in $manifest.registryValues + $manifest.services) {
    if ($item.PSObject.Properties['option'] -and !$finalize.Contains("-AddOption $($item.option)'")) { throw "Missing receipt action for $($item.option)" }
}
# Run only the restore planner, in preview, with simulated state.
$source = Get-Content PostInstall/Verify/Restore-Chamber.ps1 -Raw
$start = $source.IndexOf('function Get-SavedValue')
$end = $source.IndexOf('# --- Hosts ---',$start)
$planner = [scriptblock]::Create($source.Substring($start,$end-$start))
$Apply = $false
$ChamberSchemeGuid = '11111111-1111-1111-1111-111111111111'
function Test-Scope { return $true }
function Add-Action($Status,$Group,$Label,$Detail) {
    if ($Status -ne 'PLANNED') { throw $Status }
    return $Detail
}
$snap = [pscustomobject]@{
    activePowerScheme = 'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee'
    bcdCurrent = 'tscsyncpolicy Legacy'
    bootTimeout = 7
    powerState = [pscustomobject]@{ HibernateEnabled=0; HiberbootEnabled=0 }
    tcpGlobal = [pscustomobject]@{ ecncapability='enabled'; autotuninglevel='restricted' }
}
$plan = @(& $planner)
foreach ($expected in 'bcdedit.exe /set tscsyncpolicy Legacy','bcdedit.exe /timeout 7','powercfg.exe -h off','HiberbootEnabled = 0','netsh.exe int tcp set global ecncapability=enabled','netsh.exe int tcp set global autotuninglevel=restricted',"powercfg.exe /setactive $($snap.activePowerScheme)") {
    if ($plan -notcontains $expected) { throw "Missing $expected in $plan" }
}
foreach ($snap in @($null,[pscustomobject]@{schema=1},[pscustomobject]@{tcpGlobal=[pscustomobject]@{}})) {
    $plan = @(& $planner)
    if ($plan -notcontains 'bcdedit.exe /timeout 30' -or $plan -match 'restoredefaultschemes') { throw "Unexpected fallback $plan" }
}
Write-Output 'PowerShell, NVIDIA, receipt and restore checks passed.'

# Simulate an absent Game Bar value with and without a recorded selection.
$verify = Get-Content PostInstall/Verify/Verify-Chamber.ps1 -Raw
$start = $verify.IndexOf('$selected = @()')
$end = $verify.IndexOf('    $regSummary =',$start)
$check = [scriptblock]::Create($verify.Substring($start,$end-$start) + '} return $regFail')
$manifest = [pscustomobject]@{registryValues=@($manifest.registryValues | Where-Object { $_.PSObject.Properties['option'] -and $_.option -eq 'disable-gamebar' })}
$Detailed = $false
function ConvertTo-PsRegPath { return 'MissingDrive:\Test' }
function Add-Check { }
$receipt = [pscustomobject]@{
    completedUtc='test'; installMode='Traditional'; chamberVersion='1.4.0'
    browser=[pscustomobject]@{option=$null;result=$null;detail=''}
    selectedOptions=@('disable-gamebar')
}
if ((& $check) -ne 4) { throw 'Selected settings were skipped' }
$receipt.selectedOptions = @()
if ((& $check) -ne 0) { throw 'Unselected settings were required' }
$receipt = $null
if ((& $check) -ne 0) { throw 'Legacy receipt fallback failed' }
Write-Output 'Selected, unselected and missing receipt checks passed.'
