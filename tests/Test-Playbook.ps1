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

# Run only the Appx part of the debloat, with every Appx cmdlet and the OneDrive
# removal replaced by a stub. Nothing on this PC is queried or removed.
$source = (Get-Content Executables/Invoke-BalancedDebloat.ps1 -Raw)
$start = $source.IndexOf('function New-DebloatTarget')
$end = $source.IndexOf('function Remove-OneDrive')
$main = $source.IndexOf('$targets = if ($LauncherOnly)')
if ($start -lt 0 -or $end -lt $start -or $main -lt $end) { throw 'Debloat script layout changed' }
$debloat = [scriptblock]::Create($source.Substring($start,$end-$start) + $source.Substring($main))
$LogPath = 'test'
function Write-DebloatLog($Message,$Level) { $sim.Log += $Message }
function Remove-OneDrive { $sim.Calls += 'OneDrive' }
function Get-AppxPackage {
    [CmdletBinding()]param([switch]$AllUsers,[string]$Name)
    $sim.InstalledQueries++
    if (!$AllUsers) { throw 'Expected -AllUsers' }
    if (!$Name -and $sim.InstalledListing -eq 'throw') { throw 'listing failed' }
    if (!$Name -and $sim.InstalledListing -eq 'empty') { return }
    $sim.Installed | Where-Object { !$Name -or $_.Name -eq $Name }
    if (!$Name -and $sim.InstalledListing -eq 'error') { Write-Error 'partial listing' }
}
function Get-AppxProvisionedPackage {
    [CmdletBinding()]param([switch]$Online)
    $sim.ProvisionedQueries++
    if (!$Online) { throw 'Expected -Online' }
    $first = $sim.ProvisionedQueries -eq 1
    if ($first -and $sim.ProvisionedListing -eq 'throw') { throw 'listing failed' }
    if ($first -and $sim.ProvisionedListing -eq 'empty') { return }
    if ($first -and $sim.ProvisionedListing -eq 'error') { Write-Error 'partial listing'; return }
    $sim.Provisioned
}
function Remove-AppxPackage {
    [CmdletBinding()]param([string]$Package,[switch]$AllUsers)
    $sim.Calls += "installed $Package AllUsers=$AllUsers"
    if ($sim.Fail -contains $Package -or ($AllUsers -and $sim.FailAllUsers -contains $Package)) { throw 'removal failed' }
    $name = $Package.Split('_')[0]
    $sim.Installed = @($sim.Installed | Where-Object { $_.PackageFullName -ne $Package })
    if ($sim.Deprovisions) { $sim.Provisioned = @($sim.Provisioned | Where-Object { $_.DisplayName -ne $name }) }
}
function Remove-AppxProvisionedPackage {
    [CmdletBinding()]param([switch]$Online,[string]$PackageName)
    if (!$Online) { throw 'Expected -Online' }
    $sim.Calls += "provisioned $PackageName"
    if ($sim.Fail -contains $PackageName) { throw 'removal failed' }
    $sim.Provisioned = @($sim.Provisioned | Where-Object { $_.PackageName -ne $PackageName })
}
foreach ($name in 'Get-AppxPackage','Get-AppxProvisionedPackage','Remove-AppxPackage','Remove-AppxProvisionedPackage','Remove-OneDrive') {
    if ((Get-Command $name).CommandType -ne 'Function') { throw "$name is not stubbed" }
}
# Packages that no balanced run may touch: preserved apps, Xbox and a near match.
$bystanders = 'Microsoft.WindowsStore_1','Microsoft.GamingApp_1','Microsoft.XboxGamingOverlay_1','Microsoft.Copilot.Extra_1'
$cases = @(
    @{ Case='installed only'; Installed='microsoft.copilot_1','Microsoft.Todos_1'; Expected='installed microsoft.copilot_1 AllUsers=True','installed Microsoft.Todos_1 AllUsers=True' }
    @{ Case='provisioned only'; Provisioned='Microsoft.Copilot_1','microsoft.todos_1'; Expected='provisioned Microsoft.Copilot_1','provisioned microsoft.todos_1' }
    @{ Case='both'; Installed='Microsoft.Todos_1'; Provisioned='Microsoft.Todos_1'; Expected='installed Microsoft.Todos_1 AllUsers=True','provisioned Microsoft.Todos_1' }
    @{ Case='both, deprovisioned by the removal'; Deprovisions=$true; Installed='Microsoft.Todos_1'; Provisioned='Microsoft.Todos_1'; Expected='installed Microsoft.Todos_1 AllUsers=True' }
    @{ Case='neither'; Expected=@() }
    @{ Case='several packages with one name'; Installed='Microsoft.Todos_1','Microsoft.Todos_2'; Provisioned='Microsoft.Todos_1','Microsoft.Todos_2'; Expected='installed Microsoft.Todos_1 AllUsers=True','installed Microsoft.Todos_2 AllUsers=True','provisioned Microsoft.Todos_1','provisioned Microsoft.Todos_2' }
    @{ Case='current-user fallback'; Installed='Microsoft.Todos_1'; FailAllUsers='Microsoft.Todos_1'; Expected='installed Microsoft.Todos_1 AllUsers=True','installed Microsoft.Todos_1 AllUsers=False' }
    @{ Case='failed removal'; Installed='Microsoft.Copilot_1','Microsoft.Todos_1'; Provisioned='Microsoft.Copilot_1','Microsoft.Todos_1'; Fail='Microsoft.Copilot_1'; Expected='installed Microsoft.Copilot_1 AllUsers=True','installed Microsoft.Copilot_1 AllUsers=False','installed Microsoft.Todos_1 AllUsers=True','provisioned Microsoft.Copilot_1','provisioned Microsoft.Todos_1'; Missing='Microsoft.Copilot' }
    @{ Case='LauncherOnly'; Mode='LauncherOnly'; Installed='Microsoft.Todos_1'; Provisioned='Microsoft.XboxApp_1','Microsoft.Todos_1'; Expected='installed Microsoft.GamingApp_1 AllUsers=True','provisioned Microsoft.GamingApp_1','provisioned Microsoft.XboxApp_1' }
    @{ Case='XboxOnly'; Mode='XboxOnly'; Installed='Microsoft.Todos_1'; Expected='installed Microsoft.GamingApp_1 AllUsers=True','installed Microsoft.XboxGamingOverlay_1 AllUsers=True','provisioned Microsoft.GamingApp_1','provisioned Microsoft.XboxGamingOverlay_1' }
)
foreach ($failure in 'throw','error','empty') {
    $cases += @{ Case="listing: $failure"; Listing=$failure; Installed='Microsoft.Copilot_1','Microsoft.Todos_1'; Provisioned='Microsoft.Copilot_1','Microsoft.Todos_1'; Expected='installed Microsoft.Copilot_1 AllUsers=True','installed Microsoft.Todos_1 AllUsers=True','provisioned Microsoft.Copilot_1','provisioned Microsoft.Todos_1' }
}
foreach ($case in $cases) {
    $sim = @{
        Installed = @(@($case['Installed']) + $bystanders | Where-Object { $_ } | ForEach-Object { [pscustomobject]@{ Name=$_.Split('_')[0]; PackageFullName=$_ } })
        Provisioned = @(@($case['Provisioned']) + $bystanders | Where-Object { $_ } | ForEach-Object { [pscustomobject]@{ DisplayName=$_.Split('_')[0]; PackageName=$_ } })
        InstalledListing=$case['Listing']; ProvisionedListing=$case['Listing']; InstalledQueries=0; ProvisionedQueries=0
        Fail=@($case['Fail']); FailAllUsers=@($case['FailAllUsers']); Deprovisions=$case['Deprovisions']; Calls=@(); Log=@()
    }
    $XboxOnly = $case['Mode'] -eq 'XboxOnly'
    $LauncherOnly = $case['Mode'] -eq 'LauncherOnly'
    [void](& $debloat)
    $calls = @($sim.Calls | Where-Object { $_ -like 'installed *' }) + @($sim.Calls | Where-Object { $_ -like 'provisioned *' })
    if (($calls -join '|') -cne (@($case.Expected) -join '|')) { throw "Debloat '$($case.Case)' removed: $($calls -join ', ')" }
    if (($sim.Calls -contains 'OneDrive') -eq [bool]$case['Mode'] -or (!$case['Mode'] -and $sim.Calls[-1] -ne 'OneDrive')) { throw "Debloat '$($case.Case)' OneDrive order" }
    if ($case['Missing'] -and $sim.Log -notcontains "Not present: $($case['Missing'])") { throw "Debloat '$($case.Case)' lost a log line" }
    if (!$case['Listing'] -and ($sim.InstalledQueries -ne 1 -or $sim.ProvisionedQueries -ne 1)) { throw "Debloat '$($case.Case)' listed packages more than once" }
}
Write-Output 'Debloat removal and listing fallback checks passed.'
