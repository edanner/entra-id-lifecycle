<#
.SYNOPSIS
    Disables an Entra ID user, revokes sessions, removes licenses, and cleans up group memberships.
.DESCRIPTION
    Demonstrates a structured offboarding flow using Microsoft Graph PowerShell SDK.
    This is a portfolio demonstration script — validate in a lab before production use.
.PARAMETER UserPrincipalName
    UPN of the user to offboard.
.EXAMPLE
    .\Remove-EntraUserOffboarding.ps1 -UserPrincipalName "lea.verou@contoso.com" -WhatIf
#>
[CmdletBinding(SupportsShouldProcess=$true)]
param (
    [Parameter(Mandatory=$true)]
    [string]$UserPrincipalName
)

Import-Module Microsoft.Graph.Users
Import-Module Microsoft.Graph.Groups

Connect-MgGraph -Scopes "User.ReadWrite.All", "Group.ReadWrite.All", "Organization.Read.All"

$user = Get-MgUser -UserId $UserPrincipalName -ErrorAction SilentlyContinue

if (-not $user) {
    Write-Error "User not found: $UserPrincipalName"
    return
}

# Revoke sessions by resetting the password and blocking sign-in
$disableParams = @{
    UserId         = $user.Id
    AccountEnabled = $false
}

if ($PSCmdlet.ShouldProcess($UserPrincipalName, "Disable account")) {
    Update-MgUser @disableParams
    Write-Host "Disabled sign-in for $UserPrincipalName" -ForegroundColor Green
}

# Revoke all refresh tokens
if ($PSCmdlet.ShouldProcess($UserPrincipalName, "Revoke sessions")) {
    Revoke-MgUserSignInSession -UserId $user.Id
    Write-Host "Revoked active sessions for $UserPrincipalName" -ForegroundColor Green
}

# Remove all assigned licenses
$licenses = Get-MgUserLicenseDetail -UserId $user.Id
if ($licenses) {
    $removeIds = $licenses | Select-Object -ExpandProperty SkuId
    if ($PSCmdlet.ShouldProcess($UserPrincipalName, "Remove licenses")) {
        Set-MgUserLicense -UserId $user.Id -AddLicenses @() -RemoveLicenses $removeIds
        Write-Host "Removed licenses for $UserPrincipalName" -ForegroundColor Green
    }
}

# Remove from group memberships
$memberships = Get-MgUserMemberOf -UserId $user.Id | Where-Object { $_.OdataType -eq "#microsoft.graph.group" }
foreach ($group in $memberships) {
    if ($PSCmdlet.ShouldProcess("$UserPrincipalName -> $($group.DisplayName)", "Remove group membership")) {
        Remove-MgGroupMemberByRef -GroupId $group.Id -DirectoryObjectId $user.Id
        Write-Host "Removed from group: $($group.DisplayName)" -ForegroundColor Green
    }
}

Write-Host "Offboarding complete for $UserPrincipalName" -ForegroundColor Cyan
