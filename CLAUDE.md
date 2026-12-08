# Mr Power Pages Notifications

Power Pages (standard / Liquid site, enhanced data model) developed locally via PAC CLI.

## Target
- Environment: **DEV-Managed** — `1a53cb73-5b55-e810-a65f-09970ba68911` — https://org894dab68.crm.dynamics.com/
- Site: **DEVManaged - DevManaged** — website id `cc65e796-400f-418b-8301-1a69df18d25e`
- Other envs on this tenant: TEST-Managed (`4cfbcca1-…`), MSFT default. Do not upload to them unless asked.

## Layout
- `site/devmanaged---devmanaged/` — downloaded site source (web-pages, web-templates, content-snippets, page-templates, web-files, weblink-sets, `.portalconfig`).
- `dataverse/` — idempotent PowerShell provisioning (Azure CLI token) for solution `SiteNotificationsPoC` (publisher `MrPowerPagesNotifications`, prefix `mpp`, choice prefix 86557): table `mpp_sitenotification`, form/views, model-driven app `mpp_SiteNotifications`.

## Site Notifications PoC
- Header template renders `#site-notifications` (signed-in users only, inside `{% substitution %}` to bypass header output cache), loads web file `site-notifications.css`, and includes web template **Site Notifications Script** (the JS, wrapped in `{% raw %}`).
- `.js` is a blocked attachment extension in DEV, so JS must live in web templates, not web files.
- Site visibility is private (Entra sign-in in front of the whole site). Users must also click **Sign in** on the site for `user` to exist (notifications only render for signed-in users).
- After uploading web-file (CSS) changes: clear cache at https://devmanaged.powerappsportals.com/_services/about **and** hard-refresh (Ctrl+F5) — browsers cache web files.
- JS polls `/_api/mpp_sitenotifications` every `SiteNotifications/PollIntervalSeconds` (site setting); `SiteNotifications/Enabled` is the kill switch.
- Table permission: Global read for Authenticated Users. Web API exposed fields are in `Webapi/mpp_sitenotification/fields`.

## Workflow
```powershell
pac org who                                   # confirm DEV-Managed is selected
pac pages download --path ./site --webSiteId cc65e796-400f-418b-8301-1a69df18d25e --modelVersion 2 --overwrite
pac pages upload   --path ./site/devmanaged---devmanaged --modelVersion 2
```
- Always download (or diff) before uploading so design-studio edits aren't overwritten.
- After upload, use **Sync** in design studio / clear server cache to see changes.
- Uploads change the live DEV site: confirm with the user before running.

## Tooling
- PAC CLI (dotnet global tool `Microsoft.PowerApps.CLI.Tool`); MCP server `pac-cli` in `.mcp.json`.
- Microsoft `power-pages` Claude Code plugin (marketplace `microsoft/power-platform-skills`), enabled in `.claude/settings.json`; `/edit-site` targets non-SPA sites like this one.
