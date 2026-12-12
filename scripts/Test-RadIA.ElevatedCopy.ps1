$ErrorActionPreference = 'Stop'
$tokens = $null
$parseErrors = $null
$ast = [Management.Automation.Language.Parser]::ParseFile(
    (Join-Path $PSScriptRoot '..\build.ps1'), [ref]$tokens, [ref]$parseErrors
)
if ($parseErrors.Count -gt 0) { throw 'Build script syntax is invalid.' }
$helper = $ast.Find({
    param($node)
    $node -is [Management.Automation.Language.FunctionDefinitionAst] -and
        $node.Name -eq 'Copy-RadIAFileElevated'
}, $true)
Invoke-Expression $helper.Extent.Text

# Run the actual child script without requesting administrator privileges.
function Start-Process {
    param($FilePath, $Verb, $WindowStyle, $ArgumentList, [switch]$Wait, [switch]$PassThru)
    if ($Verb -ne 'RunAs' -or $WindowStyle -ne 'Hidden') {
        throw 'Expected a hidden elevated process.'
    }
    Microsoft.PowerShell.Management\Start-Process -FilePath $FilePath `
        -WindowStyle Hidden -ArgumentList $ArgumentList -Wait -PassThru
}

$source = [IO.Path]::GetTempFileName()
$destination = $source + "' copied.dll"
try {
    [IO.File]::WriteAllText($source, 'loader-content')
    Copy-RadIAFileElevated -Source $source -Destination $destination
    if ([IO.File]::ReadAllText($destination) -ne 'loader-content') {
        throw 'Copied contents differ.'
    }
    $failed = $false
    try {
        Copy-RadIAFileElevated -Source ($source + '.missing') -Destination $destination
    } catch {
        $failed = $_.Exception.Message -like 'Elevated copy source was not found:*'
    }
    if (-not $failed) { throw 'A missing source must fail.' }
    $failed = $false
    try {
        Copy-RadIAFileElevated -Source $source -Destination ($source + '\loader.dll')
    } catch {
        $failed = $_.Exception.Message -like 'Elevated copy failed with exit code*'
    }
    if (-not $failed) { throw 'A child copy failure must propagate.' }
    Write-Host 'Elevated copy regression checks passed (without UAC).'
} finally {
    Remove-Item -LiteralPath $source -Force
    if (Test-Path -LiteralPath $destination) {
        Remove-Item -LiteralPath $destination -Force
    }
}
