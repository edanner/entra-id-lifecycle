# Entra ID Lifecycle

Identity-hygiene auditing for Microsoft Entra ID — the reports that answer
"who can still sign in, and who *shouldn't*?" for access reviews, audits, and
tenant cleanups.

## Scripts

| Script | What it does |
|---|---|
| `Get-EntraMfaAndCaAudit.ps1` | Flags enabled users with no MFA registration, users on weak methods only (SMS/voice, not phishing-resistant), stale guest accounts, never-signed-in accounts, and summarizes Conditional Access policy coverage (enabled / report-only / disabled). |
| `Export-EntraPrivilegedRoles.ps1` | Exports every directory-role assignment — permanent **and** PIM-eligible — as a flat CSV (Role / Member / UPN / AssignmentType) ready for quarterly access review pivots. |

## Requirements

- `Microsoft.Graph` PowerShell SDK
- Scopes: `User.Read.All`, `AuditLog.Read.All`, `Policy.Read.All`,
  `UserAuthenticationMethod.Read.All`, `RoleManagement.Read.Directory`
- Interactive delegated sign-in; no stored credentials.

## Sample output

```
Enabled users: 412
  MFA not registered : 23
  Weak methods only  : 11
  Stale guests       : 7
  Never signed in    : 15
CA policies          : enabled: 9 | enabledForReportingButNotEnforced: 2
```
