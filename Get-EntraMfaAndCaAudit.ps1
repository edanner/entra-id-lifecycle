<#
.SYNOPSIS
    Audit Entra ID users for MFA-registration gaps and stale accounts.

.DESCRIPTION
    Flags the identity hygiene gaps that matter for access reviews:
      - Enabled users with no MFA methods registered
      - Users registered only for weak methods (SMS/voice — not phishing-resistant)
      - Guest accounts with no sign-in activity in -StaleDays (default 90)
      - Enabled accounts with NO recorded sign-in at all
      - Conditional Access policy coverage summary (enabled/report-only/disabled)

    Requires: Microsoft.Graph PowerShell SDK
      Scopes: User.Read.All, AuditLog.Read.All, Policy.Read.All,
              UserAuthenticationMethod.Read.All

.PARAMETER StaleDays
    Sign-in inactivity window for stale guests/accounts. Default: 90

.PARAMETER OutputDir
    Folder for CSV output. Default: .\output

.EXAMPLE
    .\Get-EntraMfaAndCaAudit.ps1 -StaleDays 60
#>
[CmdletBinding()]
param(
    [int]$StaleDays = 90,
    [string]$OutputDir = ".\output"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

Connect-MgGraph -Scopes "User.Read.All","AuditLog.Read.All","Policy.Read.All","UserAuthenticationMethod.Read.All" -NoWelcome

$cutoff = (Get-Date).AddDays(-$StaleDays)

# --- Users + sign-in activity -------------------------------------------------
$users = Get-MgUser -All -Property `
    Id,UserPrincipalName,DisplayName,UserType,AccountEnabled,CreatedDateTime,SignInActivity

$regDetails = Get-MgReportAuthenticationMethodUserRegistrationDetail -All

$regMap = @{}
foreach ($r in $regDetails) { $regMap[$r.UserPrincipalName] = $r }

$rows = foreach ($u in $users) {
    if (-not $u.AccountEnabled) { continue }
    $reg = $regMap[$u.UserPrincipalName]
    $lastIn = $null
    if ($u.SignInActivity -and $u.SignInActivity.LastSignInDateTime) {
        $lastIn = [datetime]$u.SignInActivity.LastSignInDateTime
    }
    $methods = @()
    if ($reg -and $reg.MethodsRegistered) { $methods = @($reg.MethodsRegistered) }
    $strong = $methods | Where-Object {
        $_ -match 'microsoftAuthenticator|fido|windowsHello|certificate|passkey'
    }
    [pscustomobject]@{
        UPN               = $u.UserPrincipalName
        DisplayName       = $u.DisplayName
        UserType          = $u.UserType
        Created           = $u.CreatedDateTime
        LastSignIn        = $lastIn
        NeverSignedIn     = ($null -eq $lastIn)
        Stale             = ($lastIn -and $lastIn -lt $cutoff)
        MfaRegistered     = [bool]($reg -and $reg.IsMfaRegistered)
        Methods           = ($methods -join ';')
        StrongMethod      = [bool]$strong
        Flag_MfaGap       = (-not $reg -or -not $reg.IsMfaRegistered)
        Flag_WeakMfaOnly  = ($reg -and $reg.IsMfaRegistered -and -not $strong)
        Flag_StaleGuest   = ($u.UserType -eq 'Guest' -and ($lastIn -lt $cutoff -or -not $lastIn))
        Flag_NeverSignedIn = ($null -eq $lastIn)
    }
}

# --- CA policy coverage -------------------------------------------------------
$ca = Get-MgIdentityConditionalAccessPolicy -All
$caSummary = $ca | Group-Object State | ForEach-Object {
    "{0}: {1}" -f $_.Name, $_.Count
}

New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd-HHmm'
$csv = Join-Path $OutputDir "entra-mfa-gap-audit-$stamp.csv"
$rows | Sort-Object Flag_MfaGap -Descending, Flag_StaleGuest -Descending, UPN |
    Export-Csv $csv -NoTypeInformation -Encoding UTF8

$enabled = $rows.Count
$mfaGap  = ($rows | Where-Object Flag_MfaGap).Count
$weak    = ($rows | Where-Object Flag_WeakMfaOnly).Count
$guests  = ($rows | Where-Object Flag_StaleGuest).Count
$never   = ($rows | Where-Object Flag_NeverSignedIn).Count

Write-Host "Enabled users: $enabled"
Write-Host "  MFA not registered : $mfaGap"
Write-Host "  Weak methods only  : $weak"
Write-Host "  Stale guests       : $guests"
Write-Host "  Never signed in    : $never"
Write-Host "CA policies          : $($caSummary -join ' | ')"
Write-Host "CSV: $csv"
