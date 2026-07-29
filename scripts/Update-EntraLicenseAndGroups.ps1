<#
.SYNOPSIS
    Bulk updates Entra ID user licenses and group memberships from a CSV input.
.DESCRIPTION
    Reads a CSV with columns: UserPrincipalName, AddLicenses, RemoveLicenses, AddGroups, RemoveGroups.
    This is a portfolio demonstration script — validate in a lab before production use.
.PARAMETER CsvPath
    Path to the CSV file.
.EXAMPLE
    .\Update-EntraLicenseAndGroups.ps1 -CsvPath C:\temp\user-updates.csv -WhatIf
#>
[CmdletBinding(SupportsShouldProcess=$true)]
param (
    [Parameter(Mandatory=$true)]
    [string]$CsvPath
)

Import-Module Microsoft.Graph.Users
Import-Module Microsoft.Graph.Groups

Connect-MgGraph -Scopes "User.ReadWrite.All", "Group.ReadWrite.All", "Organization.Read.All"

if (-not (Test-Path $CsvPath)) {
    Write-Error "CSV file not found: $CsvPath"
    return
}

$rows = Import-Csv -Path $CsvPath

foreach ($row in $rows) {
    $upn = $row.UserPrincipalName
    Write-Host "Processing $upn..." -ForegroundColor Cyan

    $user = Get-MgUser -UserId $upn -ErrorAction SilentlyContinue
    if (-not $user) {
        Write-Warning "User not found: $upn"
        continue
    }

    # Resolve license SKU IDs
    $addLicenseSkus = @()
    if ($row.AddLicenses) {
        $addNames = $row.AddLicenses -split ";" | ForEach-Object { $_.Trim() }
        $subscribedSkus = Get-MgSubscribedSku
        foreach ($name in $addNames) {
            $sku = $subscribedSkus | Where-Object { $_.SkuPartNumber -eq $name }
            if ($sku) {
                $addLicenseSkus += @{ SkuId = $sku.SkuId }
            } else {
                Write-Warning "License SKU not found: $name"
            }
        }
    }

    $removeLicenseIds = @()
    if ($row.RemoveLicenses) {
        $removeNames = $row.RemoveLicenses -split ";" | ForEach-Object { $_.Trim() }
        $currentLicenses = Get-MgUserLicenseDetail -UserId $user.Id
        foreach ($name in $removeNames) {
            $sku = $currentLicenses | Where-Object { $_.SkuPartNumber -eq $name }
            if ($sku) {
                $removeLicenseIds += $sku.SkuId
            } else {
                Write-Warning "User does not have license: $name"
            }
        }
    }

    if ($PSCmdlet.ShouldProcess($upn, "Update licenses")) {
        Set-MgUserLicense -UserId $user.Id -AddLicenses $addLicenseSkus -RemoveLicenses $removeLicenseIds
        Write-Host "  License update complete" -ForegroundColor Green
    }

    # Add to groups
    if ($row.AddGroups) {
        $groupsToAdd = $row.AddGroups -split ";" | ForEach-Object { $_.Trim() }
        foreach ($groupName in $groupsToAdd) {
            $group = Get-MgGroup -Filter "displayName eq '$groupName'" -ErrorAction SilentlyContinue
            if ($group) {
                if ($PSCmdlet.ShouldProcess("$upn -> $groupName", "Add to group")) {
                    New-MgGroupMember -GroupId $group.Id -DirectoryObjectId $user.Id
                    Write-Host "  Added to $groupName" -ForegroundColor Green
                }
            }
        }
    }

    # Remove from groups
    if ($row.RemoveGroups) {
        $groupsToRemove = $row.RemoveGroups -split ";" | ForEach-Object { $_.Trim() }
        foreach ($groupName in $groupsToRemove) {
            $group = Get-MgGroup -Filter "displayName eq '$groupName'" -ErrorAction SilentlyContinue
            if ($group) {
                if ($PSCmdlet.ShouldProcess("$upn -> $groupName", "Remove from group")) {
                    Remove-MgGroupMemberByRef -GroupId $group.Id -DirectoryObjectId $user.Id
                    Write-Host "  Removed from $groupName" -ForegroundColor Green
                }
            }
        }
    }
}

Write-Host "Batch update complete" -ForegroundColor Cyan
