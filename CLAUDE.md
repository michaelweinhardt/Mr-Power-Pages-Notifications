# Mr Power Pages Notifications

Power Pages (standard / Liquid site, enhanced data model) developed locally via PAC CLI.

## Target
- Environment: **DEV-Managed** — `1a53cb73-5b55-e810-a65f-09970ba68911` — https://org894dab68.crm.dynamics.com/
- Site: **DEVManaged - DevManaged** — website id `cc65e796-400f-418b-8301-1a69df18d25e`
- Other envs on this tenant: TEST-Managed (`4cfbcca1-…`), MSFT default. Do not upload to them unless asked.

## Layout
- `site/devmanaged---devmanaged/` — downloaded site source (web-pages, web-templates, content-snippets, page-templates, web-files, weblink-sets, `.portalconfig`).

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
