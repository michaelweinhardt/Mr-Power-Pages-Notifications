<#
  Provisions the admin UI for Site Notifications (run after provision-site-notifications.ps1):
    - Main form layout, Active/Inactive view columns
    - Model-driven app "Site Notifications" (+ sitemap), added to solution SiteNotificationsPoC
#>
param(
  [string]$OrgUrl = 'https://org894dab68.crm.dynamics.com',
  [string]$Solution = 'SiteNotificationsPoC'
)
$ErrorActionPreference = 'Stop'
$api = "$OrgUrl/api/data/v9.2"
$token = az account get-access-token --resource $OrgUrl --query accessToken -o tsv
$H = @{ Authorization = "Bearer $token"; Accept = 'application/json'; 'OData-Version' = '4.0' }
function Call($method, $path, $body, [switch]$InSolution) {
  $hd = $H.Clone(); if ($InSolution) { $hd['MSCRM.SolutionUniqueName'] = $Solution }
  $p = @{ Method = $method; Uri = "$api/$path"; Headers = $hd; ContentType = 'application/json; charset=utf-8' }
  if ($body) { $p.Body = [Text.Encoding]::UTF8.GetBytes(($body | ConvertTo-Json -Depth 30)) }
  Invoke-RestMethod @p
}
$entity = 'mpp_sitenotification'

# --- Main form ------------------------------------------------------------
$cls = @{ text = '{4273EDBD-AC1D-40d3-9FB2-095C621B552D}'; memo = '{E0DECE4B-6FC8-4a8f-A065-082708572369}'
          pick = '{3EF39988-22BB-4f0b-BBBE-64B5A3748AEE}'; date = '{5B773807-9FB2-42db-97C3-7A91EFF8ADFF}'
          bool = '{67FAC785-CD58-4f9f-ABB3-4B7DDC6ED5ED}'; lookup = '{270BD3DB-D9AF-4782-9025-509E298DEC0A}' }
function Cell($field, $label, $kind, $rowspan = 1) {
  "<cell id=`"{$([guid]::NewGuid())}`" rowspan=`"$rowspan`"><labels><label description=`"$label`" languagecode=`"1033`" /></labels><control id=`"$field`" classid=`"$($cls[$kind])`" datafieldname=`"$field`" /></cell>"
}
function Section($label, $cells) {
  $rows = ($cells | ForEach-Object { "<row>$_</row>" }) -join ''
  "<section showlabel=`"true`" showbar=`"false`" IsUserDefined=`"0`" id=`"{$([guid]::NewGuid())}`"><labels><label description=`"$label`" languagecode=`"1033`" /></labels><rows>$rows</rows></section>"
}
$sections = (Section 'Notification' @((Cell mpp_title Title text), (Cell mpp_message Message memo 4), '', '', '',
                                       (Cell mpp_severity Severity pick), (Cell mpp_displayas 'Display As' pick), (Cell mpp_dismissible Dismissible bool))) +
            (Section 'Schedule'     @((Cell mpp_schedulestatus 'Schedule Status' text), (Cell mpp_starton Start date), (Cell mpp_endon End date), (Cell mpp_eventon 'Event Time (countdown)' date), (Cell ownerid Owner lookup)))

# --- Form script web resource (schedule validation) -----------------------
$wrName = 'mpp_/sitenotifications/form.js'
$wrContent = [Convert]::ToBase64String([IO.File]::ReadAllBytes((Join-Path $PSScriptRoot 'webresources/sitenotification-form.js')))
$wr = (Call GET "webresourceset?`$select=webresourceid&`$filter=name eq '$wrName'").value | Select-Object -First 1
if ($wr) { Call PATCH "webresourceset($($wr.webresourceid))" @{ content = $wrContent } | Out-Null; Write-Host 'Updated web resource' }
else {
  Call POST 'webresourceset' @{ name = $wrName; displayname = 'Site Notification form script'; webresourcetype = 3; content = $wrContent } -InSolution | Out-Null
  $wr = (Call GET "webresourceset?`$select=webresourceid&`$filter=name eq '$wrName'").value[0]; Write-Host 'Created web resource'
}
$events = "<events><event name=`"onload`" application=`"false`" active=`"false`"><Handlers><Handler functionName=`"MPP.SiteNotificationForm.onLoad`" libraryName=`"$wrName`" handlerUniqueId=`"{8d1e2f3a-5b6c-4d7e-8f90-a1b2c3d4e5f6}`" enabled=`"true`" parameters=`"`" passExecutionContext=`"true`" /></Handlers></event></events>"
$libs = "<formLibraries><Library name=`"$wrName`" libraryUniqueId=`"{2c4e6a8b-1d3f-4a5b-9c7d-e0f1a2b3c4d5}`" /></formLibraries>"
$formxml = "<form><tabs><tab verticallayout=`"true`" id=`"{f56fc2a9-af71-401c-9c44-da37d28775f2}`" IsUserDefined=`"1`"><labels><label description=`"General`" languagecode=`"1033`" /></labels><columns><column width=`"100%`"><sections>$sections</sections></column></columns></tab></tabs>$events$libs</form>"
$form = (Call GET "systemforms?`$select=formid&`$filter=objecttypecode eq '$entity' and type eq 2").value[0]
Call PATCH "systemforms($($form.formid))" @{ formxml = $formxml } | Out-Null
Write-Host 'Updated main form'

# --- Views ----------------------------------------------------------------
$cols = 'mpp_title', 'mpp_schedulestatus', 'mpp_severity', 'mpp_displayas', 'mpp_starton', 'mpp_endon', 'mpp_eventon', 'modifiedon'
$attrs = ($cols | ForEach-Object { "<attribute name=`"$_`" />" }) -join ''
$cells = ($cols | ForEach-Object { "<cell name=`"$_`" width=`"$(if ($_ -eq 'mpp_title') {250} else {140})`" />" }) -join ''
$layout = "<grid name=`"resultset`" object=`"0`" jump=`"mpp_title`" select=`"1`" icon=`"1`" preview=`"1`"><row name=`"result`" id=`"mpp_sitenotificationid`">$cells</row></grid>"
foreach ($v in @(@{ name = 'Active Site Notifications'; state = 0 }, @{ name = 'Inactive Site Notifications'; state = 1 })) {
  $q = (Call GET "savedqueries?`$select=savedqueryid&`$filter=returnedtypecode eq '$entity' and name eq '$($v.name)'").value[0]
  $fetch = "<fetch version=`"1.0`" mapping=`"logical`"><entity name=`"$entity`">$attrs<attribute name=`"mpp_sitenotificationid`" /><order attribute=`"mpp_starton`" descending=`"true`" /><filter type=`"and`"><condition attribute=`"statecode`" operator=`"eq`" value=`"$($v.state)`" /></filter></entity></fetch>"
  Call PATCH "savedqueries($($q.savedqueryid))" @{ fetchxml = $fetch; layoutxml = $layout } | Out-Null
  Write-Host "Updated view $($v.name)"
}

# --- Model-driven app -----------------------------------------------------
$appUnique = 'mpp_SiteNotifications'
function GetApp { (Call GET "appmodules/Microsoft.Dynamics.CRM.RetrieveUnpublishedMultiple()?`$select=appmoduleid&`$filter=uniquename eq '$appUnique'").value | Select-Object -First 1 }
function GetSm { (Call GET "sitemaps/Microsoft.Dynamics.CRM.RetrieveUnpublishedMultiple()?`$select=sitemapid&`$filter=sitemapnameunique eq '$appUnique'").value | Select-Object -First 1 }
$app = GetApp
if (-not $app) {
  Call POST 'appmodules' @{ name = 'Site Notifications'; uniquename = $appUnique; clienttype = 4; navigationtype = 0; formfactor = 1
                                   description = 'Publish banner/toast notifications to the Power Pages site.'
                                   webresourceid = '953b9fac-1e5e-e611-80d6-00155ded156f' } -InSolution | Out-Null
  $app = GetApp
  Write-Host "Created app $($app.appmoduleid)"
}
$sm = GetSm
if (-not $sm) {
  $sitemapxml = '<SiteMap IntroducedVersion="7.0.0.0"><Area Id="mpp_area" ResourceId="SitemapDesigner.NewTitle" ShowGroups="true" IntroducedVersion="7.0.0.0"><Titles><Title LCID="1033" Title="Notifications" /></Titles><Group Id="mpp_group" IsProfile="false" IntroducedVersion="7.0.0.0"><Titles><Title LCID="1033" Title="Power Pages" /></Titles><SubArea Id="mpp_sub_notifications" Entity="mpp_sitenotification" Icon="/_imgs/imagestrips/transparent_spacer.gif" AvailableOffline="true" PassParams="false" IntroducedVersion="7.0.0.0"><Titles><Title LCID="1033" Title="Site Notifications" /></Titles></SubArea></Group></Area></SiteMap>'
  Call POST 'sitemaps' @{ sitemapname = 'Site Notifications'; sitemapnameunique = $appUnique; isappaware = $true; sitemapxml = $sitemapxml } -InSolution | Out-Null
  $sm = GetSm
  Write-Host "Created sitemap $($sm.sitemapid)"
}
$entityMeta = Call GET "EntityDefinitions(LogicalName='$entity')?`$select=MetadataId"
Call POST 'AddAppComponents' @{ AppId = $app.appmoduleid; Components = @(
  @{ '@odata.type' = 'Microsoft.Dynamics.CRM.sitemap'; sitemapid = $sm.sitemapid },
  @{ '@odata.type' = 'Microsoft.Dynamics.CRM.entity'; entityid = $entityMeta.MetadataId }) } | Out-Null
$val = Invoke-RestMethod -Uri "$api/ValidateApp(AppModuleId=$($app.appmoduleid))" -Headers $H
Write-Host "ValidateApp: $($val.AppValidationResponse.ValidationSuccess)"; $val.AppValidationResponse.ValidationIssueList | ForEach-Object { Write-Host "  $($_.ErrorType): $($_.Message)" }

Call POST 'PublishXml' @{ ParameterXml = "<importexportxml><entities><entity>$entity</entity></entities><appmodules><appmodule>$($app.appmoduleid)</appmodule></appmodules><sitemaps><sitemap>$($sm.sitemapid)</sitemap></sitemaps><webresources><webresource>{$($wr.webresourceid)}</webresource></webresources></importexportxml>" } | Out-Null
Write-Host "Published. App: $OrgUrl/main.aspx?appid=$($app.appmoduleid)"

