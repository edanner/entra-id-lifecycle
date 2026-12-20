<#
.SYNOPSIS
    Export directory-role assignments (permanent + PIM-eligible) for access review.

.DESCRIPTION
    For every Entra directory role, lists who holds it:
      - PERMANENT assignments (roleAssignments / role members)
      - ELIGIBLE (PIM) assignments when Privileged Identity Management is in use
    Output is a flat CSV reviewers can pivot: Role, Member, UPN, AssignmentType.

    Requires: Microsoft.Graph PowerShell SDK
      Scopes: RoleManagement.Read.Directory, User.Read.All,
              PrivilegedAssignmentSchedule.Read.AzureADGroup (PIM, best-effort)

.PARAMETER OutputDir
    Folder for CSV output. Default: .\output

.EXAMPLE
    .\Export-EntraPrivilegedRoles.ps1
#>
[CmdletBinding()]
param(
    [string]$OutputDir = ".\output"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

Connect-MgGraph -Scopes "RoleManagement.Read.Directory","User.Read.All" -NoWelcome

$roles = Get-MgRoleManagementDirectoryRoleDefinition -All
$assignments = Get-MgRoleManagementDirectoryRoleAssignment -All -ExpandProperty "Principal"

# principal lookup for display names (service principals & groups included)
$principalCache = @{}
function Resolve-PrincipalName([string]$id) {
    if (-not $id) { return '', '' }
    if ($principalCache.ContainsKey($id)) { return $principalCache[$id] }
    $name, $upn = $id, ''
    try {
        $u = Get-MgUser -UserId $id -Property UserPrincipalName,DisplayName -ErrorAction Stop
        $name, $upn = $u.DisplayName, $u.UserPrincipalName
    } catch {
        try {
            $sp = Get-MgServicePrincipal -ServicePrincipalId $id -Property DisplayName -ErrorAction Stop
            $name = $sp.DisplayName
        } catch {
            try {
                $g = Get-MgGroup -GroupId $id -Property DisplayName -ErrorAction Stop
                $name = $g.DisplayName
            } catch { }
        }
    }
    $principalCache[$id] = ,@($name, $upn)
    return $principalCache[$id]
}

$roleName = @{}
foreach ($r in $roles) { $roleName[$r.Id] = $r.DisplayName }

$rows = foreach ($a in $assignments) {
    $n, $upn = Resolve-PrincipalName $a.PrincipalId
    [pscustomobject]@{
        Role           = $roleName[$a.RoleDefinitionId]
        Member         = $n
        UPN            = $upn
        PrincipalId    = $a.PrincipalId
        AssignmentType = 'PERMANENT'
        AssignmentId   = $a.Id
    }
}

# --- PIM eligible assignments (best-effort; silently skipped w/o PIM) ---------
try {
    $eligible = Get-MgRoleManagementDirectoryRoleEligibilityScheduleInstance -All
    foreach ($e in $eligible) {
        $n, $upn = Resolve-PrincipalName $e.PrincipalId
        $rows += [pscustomobject]@{
            Role           = $roleName[$e.RoleDefinitionId]
            Member         = $n
            UPN            = $upn
            PrincipalId    = $e.PrincipalId
            AssignmentType = 'ELIGIBLE (PIM)'
            AssignmentId   = $e.Id
        }
    }
} catch {
    Write-Verbose "PIM eligibility read skipped: $($_.Exception.Message)"
}

New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd-HHmm'
$csv = Join-Path $OutputDir "entra-role-assignments-$stamp.csv"
$rows | Sort-Object Role, AssignmentType, Member |
    Export-Csv $csv -NoTypeInformation -Encoding UTF8

$perm = ($rows | Where-Object { $_.AssignmentType -eq 'PERMANENT' }).Count
$pim  = ($rows | Where-Object { $_.AssignmentType -ne 'PERMANENT' }).Count
Write-Host "Roles: $($roleName.Count) | Assignments: $($rows.Count) (permanent $perm / eligible $pim)"
Write-Host "CSV: $csv"
