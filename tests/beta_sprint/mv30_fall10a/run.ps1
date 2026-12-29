param([Parameter(Mandatory)][string]$Evidence,
    [string]$Godot = 'E:/godot/tools/mv30-godot/4.7.2-stable/engine/Godot_v4.7.2-stable_win64_console.exe')
$ErrorActionPreference = 'Stop'
$sourceRoot = (Resolve-Path (Join-Path $PSScriptRoot '../../..')).Path
$resolvedEvidence = [IO.Path]::GetFullPath($Evidence)
if (-not $resolvedEvidence.StartsWith('E:\godot\qa\mv30-fall10a-', [StringComparison]::OrdinalIgnoreCase)) { throw 'Use a fresh owner QA directory.' }
if (Test-Path -LiteralPath $resolvedEvidence) { throw 'Append-only evidence directory exists.' }
$project = Join-Path $resolvedEvidence 'project'
New-Item -ItemType Directory -Path $project -Force | Out-Null
# Only an isolated project receives imports/user data; no input, graphical window or save access.
foreach ($folder in @('foundation','experiments','game','production','tests/beta_sprint/mv30_fall10a')) {
    & robocopy (Join-Path $sourceRoot $folder) (Join-Path $project $folder) /E /NFL /NDL /NJH /NJS /NP /XD .godot | Out-Null
    if ($LASTEXITCODE -gt 7) { throw 'Isolated copy failed.' }
}
$profile = 'MV30_FALL10A_' + [guid]::NewGuid().ToString('N')
@"
config_version=5
[application]
config/name="$profile"
config/use_custom_user_dir=true
config/custom_user_dir_name="$profile"
[rendering]
renderer/rendering_method="gl_compatibility"
"@ | Set-Content -LiteralPath (Join-Path $project 'project.godot') -Encoding utf8
$sourceFile = Join-Path $sourceRoot 'game/levels/mutsumi/spatial_chapter/visuals/landing_echo.gd'
$record = @{head=(& git -C $sourceRoot rev-parse HEAD);profile=$profile;engine_sha256=(Get-FileHash $Godot).Hash;source_sha256=(Get-FileHash $sourceFile).Hash;headless=$true;external_input=$false}
$engineArgs = @('--headless','--audio-driver','Dummy','--path',('"'+$project+'"'),'--script','res://tests/beta_sprint/mv30_fall10a/unit.gd','--',('--report='+$resolvedEvidence+'/report.json'))
$process = Start-Process -FilePath $Godot -ArgumentList $engineArgs -WindowStyle Hidden -PassThru -RedirectStandardOutput "$resolvedEvidence/stdout.log" -RedirectStandardError "$resolvedEvidence/stderr.log"
if (-not $process.WaitForExit(55000)) { $process.Kill(); throw 'Headless test timeout.' }
$process.WaitForExit()
$record.exit_code = $process.ExitCode
$record.source_unchanged = (Get-FileHash $sourceFile).Hash -eq $record.source_sha256
$record | ConvertTo-Json | Set-Content "$resolvedEvidence/process.json"
Get-Content "$resolvedEvidence/stdout.log"
Get-Content "$resolvedEvidence/stderr.log"
if($process.ExitCode -ne 0 -or -not $record.source_unchanged -or (Get-Item "$resolvedEvidence/stderr.log").Length -gt 0 -or -not (Test-Path "$resolvedEvidence/report.json")) { throw 'Headless verification failed.' }
