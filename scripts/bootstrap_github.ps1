<#
.SYNOPSIS
    Idempotent bootstrap script for Baboumohamed/DevOps-project GitHub metadata.

.DESCRIPTION
    Creates labels, milestones, and issues using the GitHub CLI (gh), then adds
    the issues to the "Notes API - DevOps Delivery" GitHub Project.
    Safe to re-run: existing labels, milestones, and issues are skipped.
#>

[CmdletBinding()]
param(
    [string]$Owner = 'Baboumohamed',
    [string]$RepoName = 'DevOps-project',
    [string]$ProjectTitle = 'Notes API - DevOps Delivery'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$Repo = "$Owner/$RepoName"

function Test-CommandExists {
    param([string]$Name)
    return $null -ne (Get-Command $Name -ErrorAction SilentlyContinue)
}

function Invoke-Gh {
    param(
        [Parameter(Mandatory = $true)]
        [string[]]$Arguments
    )

    $output = & gh @Arguments 2>&1
    $exitCode = $LASTEXITCODE
    if ($exitCode -ne 0) {
        $text = ($output | Out-String).Trim()
        throw "gh $($Arguments -join ' ') failed (exit $exitCode): $text"
    }
    return $output
}

function New-IssueBody {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Context,
        [Parameter(Mandatory = $true)]
        [string[]]$AcceptanceCriteria
    )

    $criteriaLines = ($AcceptanceCriteria | ForEach-Object { "- [ ] $_" }) -join "`n"
    return @"
## Context
$Context

## Acceptance Criteria
$criteriaLines

## Definition of Done
- [ ] Code merged via PR with 1 peer review
- [ ] CI green
- [ ] Evidence captured (screenshot/log)
"@
}

if (-not (Test-CommandExists 'gh')) {
    Write-Error 'GitHub CLI (gh) is not installed or not in PATH.'
    exit 1
}

# Verify gh authentication and check for the project scope early
$authOutput = (& gh auth status 2>&1 | Out-String)
if ($LASTEXITCODE -ne 0) {
    Write-Error "GitHub CLI is not authenticated. Run 'gh auth login' first.`n$authOutput"
    exit 1
}

$labels = @(
    @{ Name = 'type: feature';       Color = '0E7490'; Description = 'New feature or enhancement' }
    @{ Name = 'type: test';          Color = '16A34A'; Description = 'Automated tests and test coverage' }
    @{ Name = 'type: build';         Color = 'CA8A04'; Description = 'Build, packaging, Docker, or manifests' }
    @{ Name = 'type: ci';            Color = '7C3AED'; Description = 'CI/CD pipelines and automation' }
    @{ Name = 'type: docs';          Color = '2563EB'; Description = 'Documentation and reporting' }
    @{ Name = 'area: backend';       Color = 'EA580C'; Description = 'Backend API and business logic' }
    @{ Name = 'area: observability'; Color = '0D9488'; Description = 'Metrics, logging, and tracing' }
    @{ Name = 'area: containers';    Color = '0284C7'; Description = 'Docker images and compose stacks' }
    @{ Name = 'area: pipeline';      Color = '6366F1'; Description = 'CI/CD workflows and delivery automation' }
    @{ Name = 'area: security';      Color = '991B1B'; Description = 'Security scanning and hardening' }
    @{ Name = 'area: kubernetes';    Color = '1D4ED8'; Description = 'Kubernetes manifests and cluster deployment' }
    @{ Name = 'priority: high';      Color = 'E11D48'; Description = 'High priority task' }
    @{ Name = 'priority: medium';    Color = 'D97706'; Description = 'Medium priority task' }
)

$milestones = @(
    @{ Title = 'M1 Foundation';       Description = 'Core Notes CRUD API and automated test suite.' }
    @{ Title = 'M2 Observability';    Description = 'Prometheus metrics, structured logging, and OpenTelemetry tracing.' }
    @{ Title = 'M3 Containerization'; Description = 'Container image and docker-compose local stack.' }
    @{ Title = 'M4 CI/CD';            Description = 'Automated build, test, and SAST workflows.' }
    @{ Title = 'M5 Kubernetes';       Description = 'Kubernetes manifests for kind and automated CD.' }
    @{ Title = 'M6 Hardening';        Description = 'DAST scanning and security hardening.' }
    @{ Title = 'M7 Delivery';         Description = 'Final documentation, report, and presentation.' }
)

$issues = @(
    @{
        Title     = 'feat(api): implement notes CRUD REST API'
        Labels    = @('type: feature', 'area: backend', 'priority: high')
        Milestone = 'M1 Foundation'
        Body      = New-IssueBody `
            -Context 'The Notes API is the core service for the DevOps delivery project and underpins all downstream testing, observability, containerization, and deployment tasks. Implementing a clean CRUD REST API establishes a reliable contract and baseline application health endpoint.' `
            -AcceptanceCriteria @(
                'Endpoints for creating, listing, retrieving, updating, and deleting notes are implemented (POST, GET, PUT/PATCH, DELETE).'
                'Health endpoint (/health) returns HTTP 200 with service status.'
                'Request validation and proper HTTP status codes (200, 201, 204, 400, 404) are returned.'
                'API works locally and is manually verified with curl or Swagger/OpenAPI docs.'
            )
    }
    @{
        Title     = 'test(api): add pytest suite for all endpoints'
        Labels    = @('type: test', 'area: backend')
        Milestone = 'M1 Foundation'
        Body      = New-IssueBody `
            -Context 'Automated tests are required to verify that API behavior remains correct across refactors and pipeline runs. A pytest suite covering all CRUD endpoints and error cases provides fast feedback before containerization and CI integration.' `
            -AcceptanceCriteria @(
                'pytest tests cover create, list, get, update, delete, and health endpoints.'
                'Negative test cases verify 404/400 handling for missing notes and invalid payloads.'
                'Tests are isolated and repeatable with no leftover state between runs.'
                'Running pytest exits with code 0 and reports all tests passing.'
            )
    }
    @{
        Title     = 'feat(observability): expose Prometheus metrics'
        Labels    = @('type: feature', 'area: observability')
        Milestone = 'M2 Observability'
        Body      = New-IssueBody `
            -Context 'Operational visibility into API traffic and latency requires machine-readable metrics that Prometheus can scrape. Exposing standard request metrics enables monitoring dashboards, SLO tracking, and performance regression detection.' `
            -AcceptanceCriteria @(
                '/metrics endpoint exists and returns Prometheus exposition format.'
                'Request count metric tracks total HTTP requests by method, path, and status code.'
                'Response time histogram records request duration latency.'
                'Endpoint and metrics are verified with curl after sending sample API requests.'
            )
    }
    @{
        Title     = 'feat(observability): add structured JSON logging'
        Labels    = @('type: feature', 'area: observability')
        Milestone = 'M2 Observability'
        Body      = New-IssueBody `
            -Context 'Plain-text logs are difficult to search and correlate in containerized and Kubernetes environments. Structured JSON logging makes logs easy to parse, filter, and aggregate across services.' `
            -AcceptanceCriteria @(
                'Application emits single-line JSON log entries to stdout.'
                'Each log record includes timestamp, log level, message, and request context (method, path, status, duration).'
                'Error responses include structured error details without leaking secrets.'
                'JSON output is verified by inspecting logs from sample API requests.'
            )
    }
    @{
        Title     = 'feat(observability): add OpenTelemetry request tracing'
        Labels    = @('type: feature', 'area: observability')
        Milestone = 'M2 Observability'
        Body      = New-IssueBody `
            -Context 'Distributed tracing provides end-to-end insight into how requests flow through the API and downstream components. Adding OpenTelemetry instrumentation lays the groundwork for exporting traces to Jaeger, Tempo, or an OTLP collector.' `
            -AcceptanceCriteria @(
                'OpenTelemetry SDK and framework instrumentation are integrated into the API.'
                'Incoming HTTP requests generate trace spans with route, method, and status attributes.'
                'Trace exporter is configurable via environment variables with a safe local default (e.g., console or OTLP).'
                'Generated spans are verified via local output or collector logs.'
            )
    }
    @{
        Title     = 'build(docker): add Dockerfile and docker-compose stack'
        Labels    = @('type: build', 'area: containers')
        Milestone = 'M3 Containerization'
        Body      = New-IssueBody `
            -Context 'Packaging the Notes API into a container image ensures consistent execution across developer machines, CI runners, and Kubernetes clusters. A docker-compose file lets the team run the API and supporting observability services together locally.' `
            -AcceptanceCriteria @(
                'Dockerfile builds a lean, reproducible image and runs as a non-root user.'
                '.dockerignore excludes virtual environments, caches, and local artifacts.'
                'docker-compose.yml starts the API service with healthcheck and exposed port.'
                'Full stack builds and starts cleanly with docker compose up, and API responds on /health.'
            )
    }
    @{
        Title     = 'ci(github-actions): add build and test workflow'
        Labels    = @('type: ci', 'area: pipeline')
        Milestone = 'M4 CI/CD'
        Body      = New-IssueBody `
            -Context 'Every pull request and push to main should be automatically validated to catch regressions before merge. A GitHub Actions workflow enforces consistent linting, testing, and image build checks.' `
            -AcceptanceCriteria @(
                'Workflow file exists under .github/workflows/ and triggers on push and pull_request.'
                'Pipeline installs dependencies, runs pytest, and reports results.'
                'Pipeline verifies the Docker image builds successfully.'
                'Workflow completes green on GitHub Actions.'
            )
    }
    @{
        Title     = 'ci(security): integrate SAST scan (Bandit/Semgrep)'
        Labels    = @('type: ci', 'area: security')
        Milestone = 'M4 CI/CD'
        Body      = New-IssueBody `
            -Context 'Static Application Security Testing catches common coding vulnerabilities early in the development lifecycle. Integrating Bandit or Semgrep into CI provides automated security feedback on every change.' `
            -AcceptanceCriteria @(
                'Bandit or Semgrep scan job is added to the GitHub Actions CI workflow.'
                'Scan runs automatically on pushes and pull requests targeting the application source code.'
                'High-severity findings are reviewed and resolved or documented.'
                'Scan report/output is captured as workflow output or artifact.'
            )
    }
    @{
        Title     = 'build(k8s): add Kubernetes manifests for kind'
        Labels    = @('type: build', 'area: kubernetes')
        Milestone = 'M5 Kubernetes'
        Body      = New-IssueBody `
            -Context 'Deploying the Notes API to a local kind cluster validates production-like orchestration before targeting remote clusters. Declarative Kubernetes manifests make deployment state versioned and repeatable.' `
            -AcceptanceCriteria @(
                'Manifests define Deployment, Service, and resource requests/limits for the Notes API.'
                'Liveness and readiness probes target the /health endpoint.'
                'Configuration and environment variables are cleanly externalized (ConfigMap/Secret as needed).'
                'Manifests apply cleanly to a kind cluster and the API is reachable via port-forward or ingress.'
            )
    }
    @{
        Title     = 'ci(cd): automate image publish and deploy to Kubernetes'
        Labels    = @('type: ci', 'area: pipeline')
        Milestone = 'M5 Kubernetes'
        Body      = New-IssueBody `
            -Context 'Manual image builds and kubectl applies are error-prone and slow down delivery. Automating container publishing and Kubernetes rollout completes the end-to-end CI/CD pipeline.' `
            -AcceptanceCriteria @(
                'CD workflow builds and pushes a versioned container image to the registry (e.g., GHCR).'
                'Image tags include commit SHA or release tag rather than relying only on latest.'
                'Deployment step updates the Kubernetes manifests/cluster and waits for rollout status.'
                'Successful end-to-end publish and rollout evidence is captured in workflow logs.'
            )
    }
    @{
        Title     = 'ci(security): integrate DAST scan (OWASP ZAP)'
        Labels    = @('type: ci', 'area: security')
        Milestone = 'M6 Hardening'
        Body      = New-IssueBody `
            -Context 'While SAST analyzes source code, Dynamic Application Security Testing probes the running API to uncover runtime and configuration weaknesses. Running OWASP ZAP against the live service strengthens overall security posture.' `
            -AcceptanceCriteria @(
                'OWASP ZAP baseline or API scan is configured to run against the deployed/compose API instance.'
                'DAST workflow job runs automatically or via scheduled/manual dispatch in GitHub Actions.'
                'HTML/JSON scan report is generated and uploaded as a workflow artifact.'
                'Reported alerts are triaged and critical/high issues are addressed or documented.'
            )
    }
    @{
        Title     = 'docs: write README, final report and presentation'
        Labels    = @('type: docs')
        Milestone = 'M7 Delivery'
        Body      = New-IssueBody `
            -Context 'Clear documentation enables teammates and reviewers to understand the architecture, run the project locally, and evaluate DevOps practices. Delivering the README, final report, and presentation closes out the project cleanly.' `
            -AcceptanceCriteria @(
                'README documents project overview, architecture, local setup, testing, Docker, CI/CD, and Kubernetes usage.'
                'Final report summarizes milestones, tooling decisions, security results, and lessons learned.'
                'Presentation slides cover the problem, pipeline design, observability, demo evidence, and outcomes.'
                'All links, commands, and screenshots are verified against the final repository state.'
            )
    }
)

Write-Host "Bootstrapping repository: $Repo" -ForegroundColor Cyan

# 1. Labels
Write-Host "`n[1/4] Syncing labels..." -ForegroundColor Cyan
$existingLabelsRaw = Invoke-Gh -Arguments @('label', 'list', '--repo', $Repo, '--limit', '200', '--json', 'name')
$existingLabels = @{}
foreach ($item in (($existingLabelsRaw | Out-String) | ConvertFrom-Json)) {
    $existingLabels[$item.name.ToLowerInvariant()] = $true
}

$labelsCreated = 0
$labelsSkipped = 0
foreach ($label in $labels) {
    $key = $label.Name.ToLowerInvariant()
    if ($existingLabels.ContainsKey($key)) {
        Write-Host "  SKIP label (exists): $($label.Name)" -ForegroundColor DarkGray
        $labelsSkipped++
        continue
    }

    Invoke-Gh -Arguments @(
        'label', 'create', $label.Name,
        '--repo', $Repo,
        '--color', $label.Color,
        '--description', $label.Description
    ) | Out-Null
    Write-Host "  CREATE label: $($label.Name) (#$($label.Color))" -ForegroundColor Green
    $labelsCreated++
}

# 2. Milestones
Write-Host "`n[2/4] Syncing milestones..." -ForegroundColor Cyan
$existingMilestonesRaw = Invoke-Gh -Arguments @('api', "repos/$Repo/milestones?state=all&per_page=100")
$existingMilestones = @{}
foreach ($item in (($existingMilestonesRaw | Out-String) | ConvertFrom-Json)) {
    $existingMilestones[$item.title.ToLowerInvariant()] = $true
}

$milestonesCreated = 0
$milestonesSkipped = 0
foreach ($milestone in $milestones) {
    $key = $milestone.Title.ToLowerInvariant()
    if ($existingMilestones.ContainsKey($key)) {
        Write-Host "  SKIP milestone (exists): $($milestone.Title)" -ForegroundColor DarkGray
        $milestonesSkipped++
        continue
    }

    Invoke-Gh -Arguments @(
        'api', "repos/$Repo/milestones",
        '-X', 'POST',
        '-f', "title=$($milestone.Title)",
        '-f', "description=$($milestone.Description)"
    ) | Out-Null
    Write-Host "  CREATE milestone: $($milestone.Title)" -ForegroundColor Green
    $milestonesCreated++
}

# 3. Issues
Write-Host "`n[3/4] Syncing issues..." -ForegroundColor Cyan
$existingIssuesRaw = Invoke-Gh -Arguments @('issue', 'list', '--repo', $Repo, '--state', 'all', '--limit', '200', '--json', 'title,url')
$existingIssues = @{}
foreach ($item in (($existingIssuesRaw | Out-String) | ConvertFrom-Json)) {
    $existingIssues[$item.title.ToLowerInvariant()] = $item.url
}

$issuesCreated = 0
$issuesSkipped = 0
$allIssueRecords = @()

foreach ($issue in $issues) {
    $key = $issue.Title.ToLowerInvariant()
    if ($existingIssues.ContainsKey($key)) {
        $existingUrl = $existingIssues[$key]
        Write-Host "  SKIP issue (exists): $($issue.Title)" -ForegroundColor DarkGray
        $issuesSkipped++
        $allIssueRecords += [PSCustomObject]@{
            Title  = $issue.Title
            Url    = $existingUrl
            Status = 'existing'
        }
        continue
    }

    $tempBodyFile = [System.IO.Path]::GetTempFileName()
    try {
        [System.IO.File]::WriteAllText($tempBodyFile, $issue.Body, (New-Object System.Text.UTF8Encoding($false)))

        $argsList = @(
            'issue', 'create',
            '--repo', $Repo,
            '--title', $issue.Title,
            '--body-file', $tempBodyFile,
            '--milestone', $issue.Milestone
        )
        foreach ($lbl in $issue.Labels) {
            $argsList += @('--label', $lbl)
        }

        $createdUrl = (Invoke-Gh -Arguments $argsList | Out-String).Trim()
        Write-Host "  CREATE issue: $($issue.Title) -> $createdUrl" -ForegroundColor Green
        $issuesCreated++
        $allIssueRecords += [PSCustomObject]@{
            Title  = $issue.Title
            Url    = $createdUrl
            Status = 'created'
        }
    }
    finally {
        if (Test-Path -LiteralPath $tempBodyFile) {
            Remove-Item -LiteralPath $tempBodyFile -Force -ErrorAction SilentlyContinue
        }
    }
}

# 4. GitHub Project
Write-Host "`n[4/4] Adding issues to GitHub Project '$ProjectTitle'..." -ForegroundColor Cyan

$projectListOutput = (& gh project list --owner $Owner --format json 2>&1 | Out-String)
if ($LASTEXITCODE -ne 0) {
    if ($projectListOutput -match 'missing required scopes' -or $projectListOutput -match 'read:project' -or $projectListOutput -match 'project') {
        Write-Host "ERROR: Missing GitHub 'project' scope. Run: gh auth refresh -s project" -ForegroundColor Red
        exit 1
    }
    Write-Warning "Failed to list projects: $($projectListOutput.Trim())"
}

$projectNumber = $null
$projectsAdded = 0
$projectsSkipped = 0
$projectsFailed = @()

if ($LASTEXITCODE -eq 0) {
    $projectData = $projectListOutput | ConvertFrom-Json
    $targetProject = $projectData.projects | Where-Object { $_.title -eq $ProjectTitle } | Select-Object -First 1

    if ($null -eq $targetProject) {
        Write-Warning "Project '$ProjectTitle' not found for owner '$Owner'. Skipping project item additions."
        $projectsFailed = @($allIssueRecords)
    }
    else {
        $projectNumber = $targetProject.number
        Write-Host "  Found project #$projectNumber ($($targetProject.title))" -ForegroundColor Cyan

        # Check existing project items to stay idempotent
        $existingProjectUrls = @{}
        $itemListOutput = (& gh project item-list $projectNumber --owner $Owner --limit 200 --format json 2>&1 | Out-String)
        if ($LASTEXITCODE -eq 0) {
            $itemListData = $itemListOutput | ConvertFrom-Json
            foreach ($pItem in $itemListData.items) {
                if ($null -ne $pItem.content -and $null -ne $pItem.content.url) {
                    $existingProjectUrls[$pItem.content.url.ToLowerInvariant()] = $true
                }
            }
        }

        foreach ($rec in $allIssueRecords) {
            if ($existingProjectUrls.ContainsKey($rec.Url.ToLowerInvariant())) {
                Write-Host "  SKIP project item (exists): $($rec.Title)" -ForegroundColor DarkGray
                $projectsSkipped++
                continue
            }

            $addOutput = (& gh project item-add $projectNumber --owner $Owner --url $rec.Url 2>&1 | Out-String)
            if ($LASTEXITCODE -ne 0) {
                if ($addOutput -match 'missing required scopes' -or $addOutput -match 'read:project' -or $addOutput -match 'write:project') {
                    Write-Host "ERROR: Missing GitHub 'project' scope. Run: gh auth refresh -s project" -ForegroundColor Red
                    exit 1
                }
                Write-Warning "  FAILED to add to project #$($projectNumber): $($rec.Title) ($($rec.Url)) -> $($addOutput.Trim())"
                $projectsFailed += $rec
                continue
            }

            Write-Host "  ADD to project #$($projectNumber): $($rec.Title)" -ForegroundColor Green
            $projectsAdded++
        }
    }
}

# Summary
Write-Host "`n================ SUMMARY ================" -ForegroundColor Cyan
Write-Host "Repository:         $Repo"
Write-Host "Labels created:     $labelsCreated (skipped: $labelsSkipped)"
Write-Host "Milestones created: $milestonesCreated (skipped: $milestonesSkipped)"
Write-Host "Issues created:     $issuesCreated (skipped: $issuesSkipped)"
if ($null -ne $projectNumber) {
    Write-Host "Project items added: $projectsAdded (skipped: $projectsSkipped, failed: $($projectsFailed.Count))"
}
Write-Host "`nIssue URLs:" -ForegroundColor Cyan
foreach ($rec in $allIssueRecords) {
    Write-Host "  [$($rec.Status)] $($rec.Title) -> $($rec.Url)"
}
if ($projectsFailed.Count -gt 0) {
    Write-Host "`nIssues NOT added to project '$ProjectTitle' (add manually):" -ForegroundColor Yellow
    foreach ($fail in $projectsFailed) {
        Write-Host "  - $($fail.Title) -> $($fail.Url)"
    }
}
Write-Host "=========================================" -ForegroundColor Cyan
