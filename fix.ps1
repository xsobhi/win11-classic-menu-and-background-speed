<#
.SYNOPSIS
  Two Windows 11 fixes: full right-click menu, and full-speed background work on hybrid Intel CPUs.
.EXAMPLE
  .\fix.ps1                   Apply everything
  .\fix.ps1 -Status           Show current state, change nothing
  .\fix.ps1 -Undo             Put Windows defaults back
  .\fix.ps1 -Only Menu        Limit any of the above to some of: Menu, PowerMode, Throttling
#>
[CmdletBinding()]
param(
    [switch]$Undo,
    [switch]$Status,
    [ValidateSet('Menu', 'PowerMode', 'Throttling')]
    [string[]]$Only = @('Menu', 'PowerMode', 'Throttling')
)
$ErrorActionPreference = 'Stop'

$menuKey         = 'HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}'
$throttleKey     = 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling'
$bestPerformance = [guid]'ded574b5-45a0-4f42-8737-46345c09c238'
$balanced        = [guid]::Empty

if (-not ('Win11Fixes.Power' -as [type])) {
    Add-Type -Namespace Win11Fixes -Name Power -MemberDefinition @'
[DllImport("powrprof.dll")] public static extern uint PowerSetActiveOverlayScheme(Guid scheme);
[DllImport("powrprof.dll")] public static extern uint PowerGetEffectiveOverlayScheme(out Guid scheme);
'@
}
Add-Type -AssemblyName System.Windows.Forms

function Get-PowerMode {
    $g = [guid]::Empty
    $rc = [Win11Fixes.Power]::PowerGetEffectiveOverlayScheme([ref]$g)
    if ($rc -ne 0) { throw "Could not read the power mode (error $rc)." }
    $g
}

function Get-ThrottlingOff {
    (Get-ItemProperty $throttleKey -ErrorAction Ignore).PowerThrottlingOff -eq 1
}

function Show-Status {
    $mode = Get-PowerMode
    $modeName = if ($mode -eq $bestPerformance) { 'Best performance' } elseif ($mode -eq $balanced) { 'Balanced' } else { "other ($mode)" }
    Write-Host "Full right-click menu : $(Test-Path "$menuKey\InprocServer32")"
    Write-Host "Power mode right now  : $modeName"
    Write-Host "Power Throttling off  : $(Get-ThrottlingOff)"
}

function Set-Menu {
    if ($Undo) {
        if (Test-Path $menuKey) { Remove-Item $menuKey -Recurse -Force }
    } else {
        if (-not (Test-Path "$menuKey\InprocServer32")) { New-Item "$menuKey\InprocServer32" -Force | Out-Null }
        # The default value must exist and be empty.
        Set-Item "$menuKey\InprocServer32" -Value ''
    }
    Write-Host 'Menu: done. Restart Explorer or the PC to see it.'
}

function Set-PowerMode {
    # Windows stores this separately for plugged in and battery; the call changes whichever is in use.
    if ([System.Windows.Forms.SystemInformation]::PowerStatus.PowerLineStatus -eq 'Offline') {
        Write-Warning 'PowerMode: skipped, you are on battery. Plug in and run this again.'
        return
    }
    $target = if ($Undo) { $balanced } else { $bestPerformance }
    $rc = [Win11Fixes.Power]::PowerSetActiveOverlayScheme($target)
    if ($rc -ne 0) { throw "Could not set the power mode (error $rc)." }
    Write-Host 'PowerMode: done (plugged in only).'
}

function Set-Throttling {
    $wantOff = -not $Undo
    if ((Get-ThrottlingOff) -eq $wantOff) { Write-Host 'Throttling: already set.'; return }
    $path = 'HKLM\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling'
    $regArgs = if ($Undo) { "delete $path /v PowerThrottlingOff /f" } else { "add $path /v PowerThrottlingOff /t REG_DWORD /d 1 /f" }
    # Only this step needs admin rights, so only this step asks for them.
    Start-Process reg.exe -ArgumentList $regArgs -Verb RunAs -Wait -WindowStyle Hidden
    if ((Get-ThrottlingOff) -ne $wantOff) { throw 'Throttling: the registry value did not change.' }
    Write-Host 'Throttling: done. Restart the PC to apply it.'
}

if (-not $Status) {
    if ($Only -contains 'Menu')       { Set-Menu }
    if ($Only -contains 'PowerMode')  { Set-PowerMode }
    if ($Only -contains 'Throttling') { Set-Throttling }
    Write-Host ''
}
Show-Status
