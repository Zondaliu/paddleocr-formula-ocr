#requires -Version 5.1
# Transcribe formulas boxed in the lecture slides to editable LaTeX for study notes.
[CmdletBinding()]
param(
    [string]$ImageDirectory,
    [uri]$ServerBaseUrl = 'http://localhost:1234',
    [string]$Model = 'paddleocr-vl-1.6',
    [ValidateRange(0, 2147483647)][int]$Limit = 0,
    [switch]$CheckOnly,
    [switch]$RetryFailed,
    [switch]$ReprocessAll
)

$ErrorActionPreference = 'Stop'
if (!$ImageDirectory) { $ImageDirectory = Join-Path $PSScriptRoot 'examples' }
$directory = (Get-Item -LiteralPath $ImageDirectory).FullName
$images = @(Get-ChildItem -LiteralPath $directory -File -Filter '*.png' | Sort-Object Name)
if (!$images.Count) { throw "No PNG files in $directory" }
$base = $ServerBaseUrl.AbsoluteUri.TrimEnd('/')
Write-Host "Found $($images.Count) PNGs in $directory"
if ($CheckOnly) { return }

$statePath = Join-Path $directory '.formula_ocr_state.json'
$reportPath = Join-Path $directory 'ocr-results.md'
$utf8 = [System.Text.UTF8Encoding]::new($false)

function Write-AtomicText([string]$Path, [string]$Text) {
    $temporary = "$Path.tmp"
    [IO.File]::WriteAllText($temporary, $Text, $utf8)
    if ([IO.File]::Exists($Path)) {
        [IO.File]::Replace($temporary, $Path, [NullString]::Value)
    } else {
        [IO.File]::Move($temporary, $Path)
    }
}

function Read-Formula([IO.FileInfo]$Image) {
    $encoded = [Convert]::ToBase64String([IO.File]::ReadAllBytes($Image.FullName))
    $parts = @(
        @{ type = 'image_url'; image_url = @{ url = "data:image/png;base64,$encoded"; detail = 'high' } }
        @{ type = 'text'; text = 'Formula Recognition:' }
    )
    $body = @{
        model = $Model
        messages = @(@{ role = 'user'; content = $parts })
        temperature = 0
        seed = 42
        repeat_penalty = 1.0
        max_tokens = 3072
        stream = $false
    } | ConvertTo-Json -Depth 10 -Compress
    $response = Invoke-RestMethod -Uri "$base/v1/chat/completions" -Method Post -Body ($utf8.GetBytes($body)) -ContentType 'application/json; charset=utf-8' -TimeoutSec 900
    $choice = $response.choices[0]
    if ($choice.finish_reason -eq 'length') { throw 'Output token limit reached.' }
    $content = $choice.message.content
    if ($content -isnot [string]) { $content = (@($content | ForEach-Object { $_.text }) -join [Environment]::NewLine) }
    if ([string]::IsNullOrWhiteSpace($content)) { throw 'Model returned empty content.' }
    return $content.Trim()
}

function Format-Formula([string]$Text) {
    $clean = $Text.Trim() -replace '(?s)^\x60{3}(?:latex|tex|markdown|md)?\s*\r?\n(.*?)\r?\n\x60{3}$', '$1'
    if ($clean -match '(?s)^\\\[(.*?)\\\]$' -or $clean -match '(?s)^\$\$(.*?)\$\$$' -or $clean -match '(?s)^\\\((.*?)\\\)$') {
        $clean = $Matches[1].Trim()
    }
    return ('$$', $clean, '$$') -join [Environment]::NewLine
}

function Save-Progress {
    $ordered = @($images | ForEach-Object { if ($entries.ContainsKey($_.Name)) { $entries[$_.Name] } })
    $state = [ordered]@{ version = 2; model = $Model; server = $base; entries = $ordered }
    Write-AtomicText $statePath ($state | ConvertTo-Json -Depth 8)
    $report = [Text.StringBuilder]::new()
    $success = @($ordered | Where-Object status -eq 'success').Count
    $failed = $ordered.Count - $success
    [void]$report.AppendLine("# Formula OCR`n`nThe source crops and editable LaTeX below can be used to compile formula study notes.`n`nModel: $Model | Completed: $success | Failed: $failed | Pending: $($images.Count - $ordered.Count)")
    foreach ($entry in $ordered) {
        $link = [Uri]::EscapeDataString($entry.file)
        [void]$report.AppendLine("`n## $($entry.file)`n`n![Input](./$link)`n")
        if ($entry.status -eq 'success') {
            [void]$report.AppendLine((Format-Formula $entry.content))
        } else {
            [void]$report.AppendLine("> OCR failed: $($entry.error)")
        }
    }
    Write-AtomicText $reportPath $report.ToString()
}

$lock = [IO.File]::Open((Join-Path $directory '.formula_ocr.lock'), 'OpenOrCreate', 'ReadWrite', 'None')
try {
    $entries = @{}
    if ((Test-Path -LiteralPath $statePath) -and !$ReprocessAll) {
        $saved = Get-Content -LiteralPath $statePath -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($saved.version -notin 1, 2) { throw "Unknown state version in $statePath" }
        if ($saved.model -eq $Model -and $saved.server.TrimEnd('/') -eq $base) {
            foreach ($entry in $saved.entries) {
                if ($entry.model -eq $Model) { $entries[$entry.file] = $entry }
            }
        }
    }
    $hashes = @{}
    foreach ($image in $images) {
        $hashes[$image.Name] = (Get-FileHash -LiteralPath $image.FullName -Algorithm SHA256).Hash
        if ($entries[$image.Name].sha256 -ne $hashes[$image.Name]) { $entries.Remove($image.Name) }
    }
    $processed = 0
    foreach ($image in $images) {
        $old = $entries[$image.Name]
        if ($old.status -eq 'success') { continue }
        if ($old.attempts -ge 3 -and !$RetryFailed) { continue }
        if ($Limit -gt 0 -and $processed -ge $Limit) { break }
        if ($processed -eq 0) {
            # Detect an offline or misconfigured server before recording image failures.
            $catalog = Invoke-RestMethod -Uri "$base/v1/models" -TimeoutSec 15
            if ($Model -notin @($catalog.data.id)) { throw "Model '$Model' is unavailable at $base." }
        }
        $processed++
        Write-Host "Processing $($image.Name)"
        $entry = [ordered]@{ file = $image.Name; sha256 = $hashes[$image.Name]; model = $Model; attempts = 1 + [int]$old.attempts; status = 'success'; content = $null; error = $null }
        try {
            $entry.content = Read-Formula $image
        } catch {
            $entry.status = 'failed'
            $entry.error = $_.Exception.Message
            Write-Warning "$($image.Name): $($entry.error)"
        }
        $entries[$image.Name] = $entry
        Save-Progress
    }
    if (!$processed) { Save-Progress }
    Write-Host "Processed this run: $processed. Report: $reportPath"
    $failedImages = @($images | Where-Object { $entries[$_.Name].status -eq 'failed' })
    if ($failedImages.Count) { throw "$($failedImages.Count) image(s) have outstanding failures. See the report." }
} finally {
    $lock.Dispose()
}
