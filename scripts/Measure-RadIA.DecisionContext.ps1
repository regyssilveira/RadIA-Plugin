param(
    [Parameter(Mandatory = $true)]
    [string]$LogPath,
    [string]$OutputPath = ''
)

$ErrorActionPreference = 'Stop'
$decisions = @(foreach ($line in Get-Content -LiteralPath $LogPath) {
    $start = $line.IndexOf('{')
    if ($start -lt 0) { continue }
    try { $event = $line.Substring($start) | ConvertFrom-Json } catch { continue }
    if ($event.event -eq 'agentDecision') { $event }
})
$sections = @('instructionEnvelopeCharacters', 'catalogCharacters', 'contextCharacters',
    'planCharacters', 'evidenceCharacters', 'recentStepsCharacters', 'summaryCharacters')
$measurements = foreach ($section in $sections) {
    $samples = @($decisions | Where-Object {
        $null -ne $_.PSObject.Properties[$section] -and $null -ne $_.$section
    })
    $mean = $null
    if ($samples.Count -gt 0) {
        $mean = ($samples | Measure-Object -Property $section -Average).Average
    }
    [ordered]@{ section = $section; samples = $samples.Count; averageCharacters = $mean }
}
$result = [ordered]@{
    schemaVersion = 1
    decisions = $decisions.Count
    formatRepairs = @($decisions | Where-Object { $_.formatRepair -eq $true }).Count
    measurements = @($measurements)
    note = 'Character counts are not token counts. Context subsections overlap the context total.'
} | ConvertTo-Json -Depth 5
if ($OutputPath) {
    [IO.File]::WriteAllText([IO.Path]::GetFullPath($OutputPath), $result, [Text.UTF8Encoding]::new($false))
}
$result
