# Entra ID User Lifecycle

PowerShell and Microsoft Graph scripts for automating user onboarding, offboarding, license assignment, and group membership in Entra ID (Azure AD).

## What this repo demonstrates

- Automated, repeatable Entra ID user lifecycle tasks
- Microsoft Graph PowerShell SDK usage
- Parameterized, comment-rich scripts suitable for demonstration
- Structured approach to license and group management

## Repository structure

```
entra-id-user-lifecycle/
├── README.md
└── scripts/
    ├── New-EntraUserOnboarding.ps1
    ├── Remove-EntraUserOffboarding.ps1
    └── Update-EntraLicenseAndGroups.ps1
```

## Prerequisites

- PowerShell 7.x or Windows PowerShell 5.1
- Microsoft.Graph PowerShell modules (`Microsoft.Graph.Users`, `Microsoft.Graph.Groups`, `Microsoft.Graph.Identity.DirectoryManagement`)
- Entra ID permissions: `User.ReadWrite.All`, `Group.ReadWrite.All`, `Organization.Read.All`, `Directory.ReadWrite.All`

## Quick start

1. Install the required module:

   ```powershell
   Install-Module Microsoft.Graph -Scope CurrentUser
   ```

2. Authenticate to Microsoft Graph:

   ```powershell
   Connect-MgGraph -Scopes "User.ReadWrite.All","Group.ReadWrite.All"
   ```

3. Review a script before running:

   ```powershell
   Get-Help .\scripts\New-EntraUserOnboarding.ps1 -Full
   ```

4. Run in a test tenant only — never in production without validation.

## Scripts

| Script | Purpose |
|--------|---------|
| `New-EntraUserOnboarding.ps1` | Creates a new user, assigns licenses, and adds group memberships. |
| `Remove-EntraUserOffboarding.ps1` | Disables a user, revokes sessions, and removes licenses and group memberships. |
| `Update-EntraLicenseAndGroups.ps1` | Updates an existing user's licenses and group memberships from a CSV input. |

## Required permissions

- `User.ReadWrite.All` — create, update, and disable users
- `Group.ReadWrite.All` — manage group memberships
- `Organization.Read.All` — read tenant SKU and license details
- `Directory.ReadWrite.All` — directory-level updates

## Notes

These scripts are intentionally conservative and include `-WhatIf` support. They are intended for lab, portfolio, and demonstration use. Validate all logic before using in any environment.

---

*Built for practical IT operations and project delivery demonstration.*
