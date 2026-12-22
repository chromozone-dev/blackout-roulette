# Plays a whole bot match with every mix of mutations, side by side in sandboxes. Reports script
# errors and how long the round took in game time. Bots act faster than people but at the same
# rate in every match, so compare the rows (and more than one seed). Takes about two minutes.
#
#   ./tools/pace.ps1 -Seed 7
#   ./tools/pace.ps1 -Only double,both
[CmdletBinding()]
param([double]$Speed = 4, [int]$Seed = 1, [string[]]$Only = @(), [int]$TimeoutSeconds = 240)
. "$PSScriptRoot/common.ps1"

$runs = [ordered]@{
    'last-call' = @('mutations=last_call', 'charges=3')
    'both'      = @('mutations=last_call,double_barrel')
    'double'    = @('mutations=double_barrel')
    'none'      = @('mutations=none', 'charges=3')
}
$jobs = foreach ($name in $runs.Keys) {
    if ($Only -and $name -notin ($Only -split ",")) { continue }
    $flags = $runs[$name]
    Start-Job -Name $name -ScriptBlock {
        param($launch, $name, $flags, $speed, $seed, $timeout)
        & $launch -Sandbox "pace-$name" -Bots -Autoplay -Rounds 1 -Quit -Wait -Speed $speed -Seed $seed -Flags $flags -TimeoutSeconds $timeout
    } -ArgumentList (Join-Path $PSScriptRoot 'launch.ps1'), $name, $flags, $Speed, $Seed, $TimeoutSeconds
}
$jobs | Wait-Job | Out-Null
foreach ($j in $jobs) {
    $out = Receive-Job $j 6>&1 3>&1 | ForEach-Object { "$_" }
    Write-Host "== $($j.Name)"
    $out | Select-String 'pace:|the tab|mutations:|match over|STALLED|ERROR|FAILED|Still running|CRASHED' | Select-Object -First 25 | ForEach-Object { "   $_" }
    Remove-Job $j
}
