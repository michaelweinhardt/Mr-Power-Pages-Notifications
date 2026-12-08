<#
  Provisions the Site Notifications PoC Dataverse components (idempotent):
    - Solution  SiteNotificationsPoC (publisher MrPowerPagesNotifications, prefix mpp)
    - Table     mpp_sitenotification + columns
  Auth: uses the signed-in Azure CLI account (az login).
#>
param(
  [string]$OrgUrl = 'https://org894dab68.crm.dynamics.com',
  [string]$Solution = 'SiteNotificationsPoC',
  [string]$Publisher = 'MrPowerPagesNotifications'
)
$ErrorActionPreference = 'Stop'
$api = "$OrgUrl/api/data/v9.2"
$token = az account get-access-token --resource $OrgUrl --query accessToken -o tsv
$H = @{ Authorization = "Bearer $token"; Accept = 'application/json'; 'OData-Version' = '4.0' }

function Call($method, $path, $body) {
  $hd = $H.Clone(); if ($method -eq 'POST' -and $path -like 'EntityDefinitions*') { $hd['MSCRM.SolutionUniqueName'] = $Solution }
  $p = @{ Method = $method; Uri = "$api/$path"; Headers = $hd; ContentType = 'application/json; charset=utf-8' }
  if ($body) { $p.Body = [Text.Encoding]::UTF8.GetBytes(($body | ConvertTo-Json -Depth 30)) }
  Invoke-RestMethod @p
}
function Label($text) {
  @{ '@odata.type' = 'Microsoft.Dynamics.CRM.Label'
     LocalizedLabels = @(@{ '@odata.type' = 'Microsoft.Dynamics.CRM.LocalizedLabel'; Label = $text; LanguageCode = 1033 }) }
}
function Exists($path) { try { Call GET $path | Out-Null; $true } catch { $false } }

# --- Solution -------------------------------------------------------------
$sol = (Call GET "solutions?`$select=solutionid&`$filter=uniquename eq '$Solution'").value
if (-not $sol) {
  $pub = (Call GET "publishers?`$select=publisherid&`$filter=uniquename eq '$Publisher'").value[0]
  Call POST 'solutions' @{ uniquename = $Solution; friendlyname = 'Site Notifications PoC'; version = '1.0.0.0'
                           'publisherid@odata.bind' = "/publishers($($pub.publisherid))" } | Out-Null
  Write-Host "Created solution $Solution"
} else { Write-Host "Solution $Solution exists" }

# --- Table ----------------------------------------------------------------
$entity = 'mpp_sitenotification'
if (-not (Exists "EntityDefinitions(LogicalName='$entity')?`$select=LogicalName")) {
  Call POST 'EntityDefinitions' @{
    '@odata.type' = 'Microsoft.Dynamics.CRM.EntityMetadata'
    SchemaName = 'mpp_SiteNotification'
    DisplayName = Label 'Site Notification'; DisplayCollectionName = Label 'Site Notifications'
    Description = Label 'Messages broadcast to signed-in Power Pages users as banners or toasts.'
    OwnershipType = 'UserOwned'; HasActivities = $false; HasNotes = $false; IsActivity = $false
    Attributes = @(@{
      '@odata.type' = 'Microsoft.Dynamics.CRM.StringAttributeMetadata'
      SchemaName = 'mpp_Title'; IsPrimaryName = $true; MaxLength = 200; FormatName = @{ Value = 'Text' }
      RequiredLevel = @{ Value = 'ApplicationRequired' }; DisplayName = Label 'Title'
    })
  } | Out-Null
  Write-Host "Created table $entity"
} else { Write-Host "Table $entity exists" }

# --- Columns --------------------------------------------------------------
function Choice($schema, $display, $opts) {
  @{ '@odata.type' = 'Microsoft.Dynamics.CRM.PicklistAttributeMetadata'; SchemaName = $schema; DisplayName = Label $display
     RequiredLevel = @{ Value = 'ApplicationRequired' }; DefaultFormValue = 865570000
     OptionSet = @{ '@odata.type' = 'Microsoft.Dynamics.CRM.OptionSetMetadata'; IsGlobal = $false; OptionSetType = 'Picklist'
                    Options = @($opts | ForEach-Object -Begin { $i = 0 } -Process { @{ Value = 865570000 + $i++; Label = Label $_ } }) } }
}
function DateCol($schema, $display, $desc) {
  @{ '@odata.type' = 'Microsoft.Dynamics.CRM.DateTimeAttributeMetadata'; SchemaName = $schema; DisplayName = Label $display
     Description = Label $desc; Format = 'DateAndTime'; DateTimeBehavior = @{ Value = 'UserLocal' }; RequiredLevel = @{ Value = 'None' } }
}
$columns = @(
  @{ '@odata.type' = 'Microsoft.Dynamics.CRM.MemoAttributeMetadata'; SchemaName = 'mpp_Message'; DisplayName = Label 'Message'
     MaxLength = 2000; Format = 'TextArea'; RequiredLevel = @{ Value = 'ApplicationRequired' } }
  (Choice 'mpp_Severity'  'Severity'   @('Info', 'Warning', 'Critical'))
  (Choice 'mpp_DisplayAs' 'Display As' @('Banner', 'Toast'))
  (DateCol 'mpp_StartOn' 'Start'      'Shown from this time. Empty = immediately.')
  (DateCol 'mpp_EndOn'   'End'        'Hidden after this time. Empty = until deactivated.')
  (DateCol 'mpp_EventOn' 'Event Time' 'Optional. Shows a live countdown to this time (e.g. planned restart).')
  @{ '@odata.type' = 'Microsoft.Dynamics.CRM.BooleanAttributeMetadata'; SchemaName = 'mpp_Dismissible'; DisplayName = Label 'Dismissible'
     RequiredLevel = @{ Value = 'None' }; DefaultValue = $true
     OptionSet = @{ TrueOption = @{ Value = 1; Label = Label 'Yes' }; FalseOption = @{ Value = 0; Label = Label 'No' } } }
  # Power Fx formula column (SourceType 3). Now() (not UTCNow) because Start/End are UserLocal.
  @{ '@odata.type' = 'Microsoft.Dynamics.CRM.StringAttributeMetadata'; SchemaName = 'mpp_ScheduleStatus'; DisplayName = Label 'Schedule Status'
     Description = Label 'Scheduled / Live / Expired, based on Start and End compared to now.'
     RequiredLevel = @{ Value = 'None' }; MaxLength = 20; FormatName = @{ Value = 'Text' }; SourceType = 3
     FormulaDefinition = 'If(!IsBlank(mpp_starton) && mpp_starton > Now(), "Scheduled", If(!IsBlank(mpp_endon) && mpp_endon <= Now(), "Expired", "Live"))' }
)
foreach ($c in $columns) {
  $ln = $c.SchemaName.ToLower()
  if (-not (Exists "EntityDefinitions(LogicalName='$entity')/Attributes(LogicalName='$ln')?`$select=LogicalName")) {
    Call POST "EntityDefinitions(LogicalName='$entity')/Attributes" $c | Out-Null
    Write-Host "  + column $ln"
  } else { Write-Host "  column $ln exists" }
}

Call POST 'PublishXml' @{ ParameterXml = "<importexportxml><entities><entity>$entity</entity></entities></importexportxml>" } | Out-Null
Write-Host 'Published.'

