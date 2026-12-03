<#
.SYNOPSIS
  End-to-end smoke test for the Week 6 admin verification queue and the
  approved-fix -> student feedback loop.

.DESCRIPTION
  Creates its own report, drives it to PendingVerification, exercises the queue,
  resolve / return-to-work decisions, rowVersion guards, history rows and the
  student feedback rules, then deletes only the report and media it created.

  Requires a running API, a seeded database and psql for the history probes and
  cleanup. Run from anywhere; paths default to this repository's layout.

.EXAMPLE
  pwsh -File scripts/week6_verification_smoke.ps1

.EXAMPLE
  pwsh -File scripts/week6_verification_smoke.ps1 -ApiBase http://staging.example/api/v1 `
    -DbHost db.example -DbPort 5432 -DbPassword $env:UNIFIX_DB_PASSWORD
#>
param(
  [string]$ApiBase = 'http://localhost:5080/api/v1',
  [string]$DbHost = 'localhost',
  [int]$DbPort = 55432,
  [string]$DbUser = 'postgres',
  [string]$DbName = 'unifix',
  [string]$DbPassword = 'postgres',
  # Optional explicit paths. Empty values fall back to the repo defaults / PATH.
  [string]$Psql = '',
  [string]$MediaRoot = '',
  [string]$Image = '',
  # Demo account password from db/seed.sql.
  [string]$SeedPassword = 'Passw0rd!'
)

$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSScriptRoot
$Base = $ApiBase.TrimEnd('/')
$origin = $Base -replace '/api/v[0-9]+/?$', ''
$HealthUrl = "$origin/health/live"

if (-not $Psql) {
  $localPsql = Join-Path $repoRoot '.tools\pgsql\bin\psql.exe'
  $Psql = if (Test-Path $localPsql) { $localPsql } else { 'psql' }
}
if (-not $MediaRoot) { $MediaRoot = Join-Path $repoRoot 'src\UniFix.Api\bin\Debug\net10.0\media' }
if (-not $Image) { $Image = Join-Path $repoRoot 'mobile\web\favicon.png' }

if (-not (Get-Command $Psql -ErrorAction SilentlyContinue)) {
  throw "psql not found at '$Psql'. Pass -Psql or put psql on PATH; it is required for history probes and cleanup."
}
if (-not (Test-Path $Image)) {
  throw "Smoke image not found at '$Image'. Pass -Image with any PNG file."
}

$Tmp = Join-Path $env:TEMP ("unifix-week6-smoke-" + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $Tmp | Out-Null

$reportId = $null
$previousPgPassword = $env:PGPASSWORD
$env:PGPASSWORD = $DbPassword

function Invoke-Api {
  param([string]$Method, [string]$Path, [string]$Token, $Body, [string]$IdempotencyKey, [string]$FormFile, [string]$FormKind)
  $out = Join-Path $Tmp 'response.json'
  if (Test-Path $out) { Remove-Item $out -Force }
  $curlArgs = @('-sS', '-X', $Method, "$Base$Path", '-o', $out, '-w', '%{http_code}', '-H', 'Accept: application/json')
  if ($Token) { $curlArgs += @('-H', "Authorization: Bearer $Token") }
  if ($IdempotencyKey) { $curlArgs += @('-H', "Idempotency-Key: $IdempotencyKey") }
  if ($null -ne $Body) {
    $bodyFile = Join-Path $Tmp 'request.json'
    [IO.File]::WriteAllText($bodyFile, ($Body | ConvertTo-Json -Depth 20 -Compress), [Text.Encoding]::UTF8)
    $curlArgs += @('-H', 'Content-Type: application/json', '--data-binary', "@$bodyFile")
  }
  if ($FormFile) { $curlArgs += @('-F', "file=@$FormFile;type=image/png", '-F', "kind=$FormKind") }
  $codeText = (& curl.exe @curlArgs 2>$null | Select-Object -Last 1).ToString().Trim()
  $raw = if (Test-Path $out) { Get-Content $out -Raw } else { '' }
  $parsed = $null
  if ($raw) { try { $parsed = $raw | ConvertFrom-Json } catch { $parsed = $raw } }
  return [pscustomobject]@{ Code = [int]$codeText; Body = $parsed; Raw = $raw }
}

function Assert-Code($response, [int]$expected, [string]$label) {
  if ($response.Code -ne $expected) { throw "$label -- expected HTTP $expected, got $($response.Code): $($response.Raw)" }
  Write-Host "PASS  $label"
}

function Assert-True($condition, [string]$label) {
  if (-not $condition) { throw "$label failed" }
  Write-Host "PASS  $label"
}

function Login([string]$email) {
  $response = Invoke-Api 'POST' '/auth/login' -Body @{ email = $email; password = $SeedPassword }
  Assert-Code $response 200 "Sign in as $email"
  return $response.Body.accessToken
}

function Invoke-Psql([string]$sql) {
  return (& $Psql -h $DbHost -p $DbPort -U $DbUser -d $DbName -Atc $sql 2>$null | Out-String).Trim()
}

try {
  $healthCode = (& curl.exe -sS -o NUL -w '%{http_code}' $HealthUrl 2>$null | Select-Object -Last 1).ToString().Trim()
  Assert-True ($healthCode -eq '200') "API is reachable at $HealthUrl"

  $student = Login 'hana.student@wsu.edu.et'
  $admin = Login 'admin@wsu.edu.et'
  $technician = Login 'yohannes.tech@wsu.edu.et'

  # --- Prepare a fresh report and drive it to PendingVerification -----------------
  $buildings = Invoke-Api 'GET' '/buildings' $student
  Assert-Code $buildings 200 'Student can list buildings'
  $building = $buildings.Body | Where-Object { $_.isActive } | Select-Object -First 1
  $locations = Invoke-Api 'GET' ("/locations?buildingId=$($building.id)") $student
  Assert-Code $locations 200 'Student can list locations'
  $location = $locations.Body | Where-Object { $_.isActive } | Select-Object -First 1
  $categories = Invoke-Api 'GET' '/categories' $student
  Assert-Code $categories 200 'Student can list categories'
  $category = $categories.Body | Select-Object -First 1

  $unique = [guid]::NewGuid().ToString('N').Substring(0, 8)
  $created = Invoke-Api 'POST' '/reports' $student -IdempotencyKey $unique -Body @{
    title = "Week 6 verification smoke $unique"
    categoryId = $category.id
    locationId = $location.id
    description = 'Automated admin verification queue verification.'
    priority = 'Normal'
    qrToken = $null
  }
  Assert-Code $created 201 'Student submitted a fresh report'
  $reportId = $created.Body.id

  $earlyFeedback = Invoke-Api 'POST' "/reports/$reportId/feedback" $student -Body @{
    rating = 5; comment = 'too early'
  }
  Assert-Code $earlyFeedback 422 'Feedback is rejected before admin approval'
  Assert-True ($earlyFeedback.Body.code -eq 'validation_failed') 'Early feedback is validation_failed'

  $triage = Invoke-Api 'PATCH' "/reports/$reportId/status" $admin -Body @{
    to = 'UnderReview'; note = 'Week 6 smoke triage'; rowVersion = $created.Body.rowVersion
  }
  Assert-Code $triage 200 'Admin triages the report'

  $departments = Invoke-Api 'GET' '/departments' $admin
  $it = $departments.Body | Where-Object { $_.code -eq 'IT' } | Select-Object -First 1
  $users = Invoke-Api 'GET' '/users' $admin
  $techUser = $users.Body | Where-Object { $_.email -eq 'yohannes.tech@wsu.edu.et' -and $_.roles -contains 'Technician' } | Select-Object -First 1
  $assigned = Invoke-Api 'POST' "/reports/$reportId/assign" $admin -Body @{
    technicianId = $techUser.id; departmentId = $it.id; priority = 'High'
    note = 'Week 6 smoke assignment'; rowVersion = $triage.Body.rowVersion
  }
  Assert-Code $assigned 200 'Admin assigns the technician'

  $started = Invoke-Api 'POST' "/reports/$reportId/accept" $technician -Body @{ rowVersion = $assigned.Body.rowVersion }
  Assert-Code $started 200 'Technician accepts the task'

  $workNote = Invoke-Api 'POST' "/reports/$reportId/work-updates" $technician -Body @{ description = 'week6-smoke: checked the cable.' }
  Assert-Code $workNote 201 'Technician records an internal work note'

  $upload = Invoke-Api 'POST' "/reports/$reportId/images" $technician -FormFile $Image -FormKind 'Completion'
  Assert-Code $upload 201 'Technician uploads completion evidence'

  $submitted = Invoke-Api 'POST' "/reports/$reportId/submit" $technician -Body @{
    evidenceMediaIds = @($upload.Body.id); note = 'week6-smoke: replaced the cable.'
    rowVersion = $started.Body.rowVersion
  }
  Assert-Code $submitted 200 'Technician submits work for verification'
  Assert-True ($submitted.Body.status -eq 'PendingVerification') 'Report is awaiting verification'
  $pendingVersion = [string]$submitted.Body.rowVersion
  $completionCount = @($submitted.Body.media | Where-Object { $_.kind -eq 'Completion' }).Count
  Assert-True ($completionCount -ge 1) 'Completion evidence is present on the report detail'

  # --- Queue: admin only, pending only, rowVersion included -----------------------
  $queue = Invoke-Api 'GET' '/reports/verification?limit=100' $admin
  Assert-Code $queue 200 'Admin can view the verification queue'
  $ownRow = @($queue.Body.items | Where-Object { $_.id -eq $reportId })
  Assert-True ($ownRow.Count -eq 1) 'Queue contains the submitted report'
  Assert-True ($ownRow[0].rowVersion -eq $pendingVersion) 'Queue item carries rowVersion'
  Assert-True (@($queue.Body.items | Where-Object { $_.status -ne 'PendingVerification' }).Count -eq 0) 'Queue contains only PendingVerification reports'
  Assert-True ($null -ne $ownRow[0].assignee -and $null -ne $ownRow[0].department) 'Queue shows assignee and department'
  Assert-True ($null -ne $ownRow[0].location -and $null -ne $ownRow[0].category) 'Queue shows location and category'

  $techQueue = Invoke-Api 'GET' '/reports/verification' $technician
  Assert-Code $techQueue 403 'Technician cannot view the verification queue'
  $studentQueue = Invoke-Api 'GET' '/reports/verification' $student
  Assert-Code $studentQueue 403 'Student cannot view the verification queue'

  $adminLog = Invoke-Api 'GET' "/reports/$reportId/work-updates" $admin
  Assert-Code $adminLog 200 'Admin can read internal work notes'
  Assert-True (@($adminLog.Body | Where-Object { $_.description -like 'week6-smoke:*' }).Count -ge 1) 'Internal note is visible during verification'

  # --- Reason and stale-row guards ------------------------------------------------
  $noReason = Invoke-Api 'POST' "/reports/$reportId/return-to-work" $admin -Body @{ rowVersion = $pendingVersion }
  Assert-Code $noReason 422 'Return without a reason is rejected'
  Assert-True ($noReason.Body.code -eq 'validation_failed') 'Missing reason is validation_failed'
  Assert-True ($noReason.Raw -match 'note') 'Validation error names the note field'

  $techResolve = Invoke-Api 'POST' "/reports/$reportId/resolve" $technician -Body @{ rowVersion = $pendingVersion }
  Assert-Code $techResolve 403 'Technician cannot resolve a report'
  $studentResolve = Invoke-Api 'POST' "/reports/$reportId/resolve" $student -Body @{ rowVersion = $pendingVersion }
  Assert-Code $studentResolve 403 'Student cannot resolve a report'

  $reprioritised = Invoke-Api 'PATCH' "/reports/$reportId/priority" $admin -Body @{
    priority = 'Normal'; reason = 'week6-smoke: stale token probe'; rowVersion = $pendingVersion
  }
  Assert-Code $reprioritised 200 'Priority override advances rowVersion without changing status'
  Assert-True ($reprioritised.Body.status -eq 'PendingVerification') 'Report is still awaiting verification'

  $stale = Invoke-Api 'POST' "/reports/$reportId/resolve" $admin -Body @{ rowVersion = $pendingVersion }
  Assert-Code $stale 409 'Stale rowVersion is rejected'
  Assert-True ($stale.Body.code -eq 'stale_row') 'Stale decision returns stale_row'

  $fresh = Invoke-Api 'GET' "/reports/$reportId" $admin
  Assert-Code $fresh 200 'Admin reloads the report after a conflict'
  $freshVersion = [string]$fresh.Body.rowVersion

  # --- Alias boundaries: only PendingVerification can be verified -----------------
  $returned = Invoke-Api 'POST' "/reports/$reportId/return-to-work" $admin -Body @{
    note = 'week6-smoke: the cable needs a second check.'; rowVersion = $freshVersion
  }
  Assert-Code $returned 200 'Admin returns the report with a reason'
  Assert-True ($returned.Body.status -eq 'InProgress') 'Returned report is InProgress'
  $returnNoteCount = Invoke-Psql "select count(*) from report_history where report_id = '$reportId' and old_status::text = 'PendingVerification' and new_status::text = 'InProgress' and note = 'week6-smoke: the cable needs a second check.';"
  Assert-True ($returnNoteCount -eq '1') 'Return reason is recorded in report history'

  $busyVersion = [string]$returned.Body.rowVersion
  $staleAfterStatusChange = Invoke-Api 'POST' "/reports/$reportId/resolve" $admin -Body @{ rowVersion = $freshVersion }
  Assert-Code $staleAfterStatusChange 409 'Stale token wins over the status guard'
  Assert-True ($staleAfterStatusChange.Body.code -eq 'stale_row') 'Concurrent status change reports stale_row'
  $resolveInProgress = Invoke-Api 'POST' "/reports/$reportId/resolve" $admin -Body @{ rowVersion = $busyVersion }
  Assert-Code $resolveInProgress 409 'InProgress report cannot be resolved through the alias'
  Assert-True ($resolveInProgress.Body.code -eq 'invalid_transition') 'Wrong status is invalid_transition'
  $returnInProgress = Invoke-Api 'POST' "/reports/$reportId/return-to-work" $admin -Body @{ note = 'nope'; rowVersion = $busyVersion }
  Assert-Code $returnInProgress 409 'InProgress report cannot be returned again through the alias'

  $resubmitted = Invoke-Api 'POST' "/reports/$reportId/submit" $technician -Body @{
    evidenceMediaIds = @(); note = 'week6-smoke: rechecked and confirmed.'
    rowVersion = $busyVersion
  }
  Assert-Code $resubmitted 200 'Technician resubmits the returned work'
  $resolveVersion = [string]$resubmitted.Body.rowVersion

  $resolved = Invoke-Api 'POST' "/reports/$reportId/resolve" $admin -Body @{
    note = 'week6-smoke: verified'; rowVersion = $resolveVersion
  }
  Assert-Code $resolved 200 'Admin resolves the report'
  Assert-True ($resolved.Body.status -eq 'Resolved') 'Resolved status returned'
  Assert-True ($null -ne $resolved.Body.resolvedAt) 'resolvedAt is set'
  Assert-True (@($resolved.Body.timeline | Where-Object { $_.newStatus -eq 'Resolved' -and $_.note -eq 'week6-smoke: verified' }).Count -eq 1) 'Resolve decision appears in the timeline'

  $resolveHistory = Invoke-Psql "select count(*) from report_history where report_id = '$reportId' and old_status::text = 'PendingVerification' and new_status::text = 'Resolved' and changed_by_id = (select id from users where email = 'admin@wsu.edu.et');"
  Assert-True ($resolveHistory -eq '1') 'Resolve history records the acting admin'

  # --- Student is asked whether the approved fix solved the problem ---------------
  $feedback = Invoke-Api 'POST' "/reports/$reportId/feedback" $student -Body @{
    rating = 5; comment = 'Yes, the light works now.'
  }
  Assert-Code $feedback 200 'Student confirms the approved fix solved the problem'
  Assert-True ($feedback.Body.feedback.rating -eq 5) 'Feedback rating is stored on the detail'
  $duplicateFeedback = Invoke-Api 'POST' "/reports/$reportId/feedback" $student -Body @{
    rating = 4; comment = 'second answer'
  }
  Assert-Code $duplicateFeedback 409 'Feedback can only be submitted once'
  Assert-True ($duplicateFeedback.Body.code -eq 'feedback_exists') 'Duplicate feedback code'
  $techFeedback = Invoke-Api 'POST' "/reports/$reportId/feedback" $technician -Body @{ rating = 5 }
  Assert-Code $techFeedback 403 'Technician cannot leave student feedback'
  $resolvedList = Invoke-Api 'GET' '/reports?status=Resolved&limit=100' $student
  Assert-Code $resolvedList 200 'Student list loads resolved reports'
  $answered = @($resolvedList.Body.items | Where-Object { $_.id -eq $reportId })
  Assert-True ($answered.Count -eq 1 -and $answered[0].hasFeedback -eq $true) 'List hides the feedback prompt after an answer'

  $afterQueue = Invoke-Api 'GET' '/reports/verification?limit=100' $admin
  Assert-Code $afterQueue 200 'Queue refreshes after a decision'
  Assert-True (@($afterQueue.Body.items | Where-Object { $_.id -eq $reportId }).Count -eq 0) 'Decided report is removed from the queue'

  # --- Existing permissions still hold -------------------------------------------
  $studentDetail = Invoke-Api 'GET' "/reports/$reportId" $student
  Assert-True ($studentDetail.Code -in @(200, 404)) 'Student report visibility rule unchanged'
  $otherTechnician = Login 'meseret.tech@wsu.edu.et'
  $otherDetail = Invoke-Api 'GET' "/reports/$reportId" $otherTechnician
  Assert-Code $otherDetail 404 'Other technician still cannot view the task'

  Write-Host ''
  Write-Host 'WEEK 6 VERIFICATION SMOKE: ALL CHECKS PASSED'
}
finally {
  if ($reportId) {
    try {
      $storageKey = Invoke-Psql "select storage_key from report_media where report_id = '$reportId' limit 1;"
      Invoke-Psql "alter table report_history disable trigger trg_report_history_append_only;" | Out-Null
      try {
        Invoke-Psql "delete from reports where id = '$reportId';" | Out-Null
      }
      finally {
        # Never leave the append-only guard disabled, even if the delete failed.
        Invoke-Psql "alter table report_history enable trigger trg_report_history_append_only;" | Out-Null
      }
      if ($storageKey) {
        $file = Join-Path $MediaRoot ($storageKey -replace '/', '\')
        if (Test-Path $file) { Remove-Item $file -Force }
      }
    }
    catch {
      Write-Warning "Cleanup failed for report $reportId. Re-enable trg_report_history_append_only if it is still disabled. $_"
    }
  }
  if ($null -eq $previousPgPassword) { Remove-Item Env:PGPASSWORD -ErrorAction SilentlyContinue }
  else { $env:PGPASSWORD = $previousPgPassword }
  Remove-Item -Recurse -Force $Tmp -ErrorAction SilentlyContinue
}
