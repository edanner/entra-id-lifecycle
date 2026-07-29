<#
.SYNOPSIS
    Creates a new Entra ID user, assigns licenses, and adds group memberships.
.DESCRIPTION
    Demonstrates a structured onboarding flow using Microsoft Graph PowerShell SDK.
    This is a portfolio demonstration script — validate in a lab before production use.
.PARAMETER DisplayName
    Full name of the new user.
.PARAMETER UserPrincipalName
    Email / UPN of the new user.
.PARAMETER Department
    Department for the user.
.PARAMETER LicenseSkuPartNumber
    SKU part number to assign (e.g., "SPE_E5").
.EXAMPLE
    .\New-EntraUserOnboarding.ps1 -DisplayName "Ada Lovelace" -UserPrincipalName "ada@contoso.com" -Department "Engineering" -LicenseSkuPartNumber "SPE_E5"
#>
[CmdletBinding(SupportsShouldProcess=$true)]
param (
    [Parameter(Mandatory=$true)]
    [string]$DisplayName,

    [Parameter(Mandatory=$true)]
    [string]$UserPrincipalName,

    [Parameter(Mandatory=$true)]
    [string]$Department,

    [Parameter(Mandatory=$true)]
    [string]$LicenseSkuPartNumber,

    [string[]]$GroupNames = @("All Users")
)

# Requires Microsoft.Graph.Users and Microsoft.Graph.Groups
Import-Module Microsoft.Graph.Users
Import-Module Microsoft.Graph.Groups

# Connect to Microsoft Graph
Connect-MgGraph -Scopes "User.ReadWrite.All", "Group.ReadWrite.All", "Organization.Read.All"

# Locate the license SKU in the tenant
$sku = Get-MgSubscribedSku | Where-Object { $_.SkuPartNumber -eq $LicenseSkuPartNumber }

if (-not $sku) {
    Write-Error "License SKU $LicenseSkuPartNumber not found in tenant."
    return
}

# Construct password profile
$passwordProfile = @{
    Password = -join ((33..126) | Get-Random -Count 18 | ForEach-Object { [char]$_ })
    ForceChangePasswordNextSignIn = $true
}

$mailNickname = ($UserPrincipalName -split "@")[0]

$userParams = @{
    DisplayName       = $DisplayName
    UserPrincipalName = $UserPrincipalName
    MailNickname      = $mailNickname
    Department        = $Department
    AccountEnabled    = $true
    PasswordProfile   = $passwordProfile
}

if ($PSCmdlet.ShouldProcess($UserPrincipalName, "Create Entra ID user")) {
    $newUser = New-MgUser @userParams
    Write-Host "Created user: $($newUser.UserPrincipalName)" -ForegroundColor Green
}

# Assign license
if ($PSCmdlet.ShouldProcess($UserPrincipalName, "Assign license $LicenseSkuPartNumber")) {
    $licenseAssignment = @{
        SkuId = $sku.SkuId
    }
    Set-MgUserLicense -UserId $UserPrincipalName -AddLicenses @($licenseAssignment) -RemoveLicenses @()
    Write-Host "Assigned license: $LicenseSkuPartNumber" -ForegroundColor Green
}

# Add to groups
foreach ($groupName in $GroupNames) {
    $group = Get-MgGroup -Filter "displayName eq '$groupName'"
    if ($group) {
        if ($PSCmdlet.ShouldProcess("$UserPrincipalName -> $groupName", "Add group membership")) {
            New-MgGroupMember -GroupId $group.Id -DirectoryObjectId (Get-MgUser -UserId $UserPrincipalName).Id
            Write-Host "Added to group: $groupName" -ForegroundColor Green
        }
    } else {
        Write-Warning "Group not found: $groupName"
    }
}

Write-Host "Onboarding complete for $UserPrincipalName" -ForegroundColor Cyan
