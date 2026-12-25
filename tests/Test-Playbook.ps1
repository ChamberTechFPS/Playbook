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

# Run the snapshot, task and package lookups against stubs. A failed or empty
# listing must give the same result as a good one, by asking for each item.
& {
    $ast = [Management.Automation.Language.Parser]::ParseInput($source,[ref]$null,[ref]$null)
    foreach ($name in 'Get-AppxListing','Find-AppxPackage') {
        . ([scriptblock]::Create($ast.Find({ $args[0] -is [Management.Automation.Language.FunctionDefinitionAst] -and $args[0].Name -eq $name },$true).Extent.Text))
    }
    function Get-Section($From,$To) {
        $start = $source.IndexOf($From)
        $end = $source.IndexOf($To,$start)
        if ($start -lt 0 -or $end -lt 0) { throw "Section not found: $From" }
        return $source.Substring($start,$end-$start)
    }
    $snapshotLookup = [scriptblock]::Create((Get-Section '    $installedAppx = @()' '    $snapshotObj =') + '; ConvertTo-Json -Compress @{ appxPresent = $installedAppx }')
    $taskScope = [scriptblock]::Create((Get-Section '# --- Scheduled tasks ---' '# --- Services ---'))
    $debloatScope = [scriptblock]::Create((Get-Section '# --- Debloat ---' '# --- Chamber companion ---'))

    function Write-Host { }
    function Add-Action($Status,$Group,$Label,$Detail) { $log.Add("$Status|$Label|$Detail") }
    function Get-AppxPackage([switch]$AllUsers,[string]$Name,$ErrorAction) {
        $calls.Add("appx $Name")
        if (-not $Name) {
            if ($mode -eq 'throws') { throw 'listing failed' }
            if ($mode -eq 'empty') { return }
            if ($mode -eq 'partial') { $all[0]; Write-Error 'listing incomplete' -ErrorAction $ErrorAction; return }
        }
        $all | Where-Object { ($AllUsers -or $_.User) -and (-not $Name -or $_.Name -eq $Name) }
    }
    function Get-ScheduledTask($TaskPath,$TaskName,$ErrorAction) {
        $calls.Add("task $TaskName")
        if (-not $TaskName) {
            if ($mode -eq 'throws') { throw 'listing failed' }
            if ($mode -eq 'empty') { return }
            if ($mode -eq 'partial') { $tasks[0]; Write-Error 'listing incomplete' -ErrorAction $ErrorAction; return }
        }
        $tasks | Where-Object { -not $TaskName -or ($_.TaskPath -eq $TaskPath -and $_.TaskName -eq $TaskName) }
    }
    function Enable-ScheduledTask($InputObject,$ErrorAction) {
        if (-not [object]::ReferenceEquals($InputObject,$tasks[0])) { throw 'Not the original task object' }
    }
    function Add-AppxPackage([switch]$DisableDevelopmentMode,$Register,$ErrorAction) { $log.Add("register $Register") }
    function Test-Path($LiteralPath) { return $true }

    $manifest = [pscustomobject]@{
        debloat = [pscustomobject]@{ balanced=@('App.Staged','App.Gone','App.User'); xbox=@('App.Xbox') }
        scheduledTasks = @('Off','On','Missing' | ForEach-Object { [pscustomobject]@{ path="\A\$_"; state='disable' } })
    }
    $tasks = @(
        [pscustomobject]@{ TaskPath='\A\'; TaskName='Off'; State='Disabled' }
        [pscustomobject]@{ TaskPath='\A\'; TaskName='On'; State='Ready' }
        [pscustomobject]@{ TaskPath='\B\'; TaskName='Missing'; State='Ready' }
    )
    $packages = @(
        [pscustomobject]@{ Name='app.xbox'; User=$true; InstallLocation='C:\x' }
        [pscustomobject]@{ Name='App.User'; User=$true; InstallLocation='C:\u' }
        [pscustomobject]@{ Name='App.Staged'; User=$false; InstallLocation='C:\s1' }
        [pscustomobject]@{ Name='App.Staged'; User=$false; InstallLocation='C:\s2' }
        [pscustomobject]@{ Name='Other'; User=$true; InstallLocation='C:\o' }
    )
    $IncludeXbox = $true
    foreach ($mode in 'ok','throws','empty','partial') {
        $calls = [Collections.Generic.List[string]]::new()
        foreach ($case in @(
            @{ all=$packages; json='["App.Staged","App.User","App.Xbox"]' }
            @{ all=@($packages[1]); json='["App.User"]' }
            @{ all=@($packages[4]); json='[]' }
        )) {
            $all = $case.all
            $got = & $snapshotLookup
            if ($got -cne ('{"appxPresent":' + $case.json + '}')) { throw "Snapshot packages ($mode): $got" }
        }
        $all = $packages
        foreach ($Apply in $false,$true) {
            $log = [Collections.Generic.List[string]]::new()
            & $taskScope
            & $debloatScope
            $expected = if ($Apply) {
                'RESTORED|\A\Off|enabled','SKIPPED|\A\On|already Ready','SKIPPED|\A\Missing|not present on this build',
                'register C:\s1\AppXManifest.xml','register C:\s2\AppXManifest.xml','RESTORED|App.Staged|re-registered from staged files'
            } else {
                'PLANNED|\A\Off|enable','SKIPPED|\A\On|already Ready','SKIPPED|\A\Missing|not present on this build',
                'PLANNED|App.Staged|re-register from staged files'
            }
            $expected += 'MANUAL|Fully removed packages|1 package(s) were deprovisioned and cannot be restored without install media. Reinstall from the Microsoft Store.'
            if (($log -join [Environment]::NewLine) -cne ($expected -join [Environment]::NewLine)) { throw "Restore lookups ($mode, Apply=$Apply): $($log -join '; ')" }
        }
        # Three snapshots, two task scopes and two listings in each debloat scope.
        if ($mode -eq 'ok' -and $calls.Count -ne 9) { throw "Expected 9 listings, got $($calls.Count)" }
    }
}
Write-Output 'Batched snapshot and restore lookup checks passed.'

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
