# Build a project plugin without launching the editor or touching a live project.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$EngineRoot,
    [Parameter(Mandatory)][string]$Output
)
$ErrorActionPreference = 'Stop'
$engine = (Resolve-Path -LiteralPath (Join-Path $EngineRoot 'Engine')).Path
$version = Get-Content "$engine/Build/Build.version" -Raw | ConvertFrom-Json
if ($version.MajorVersion -ne 5 -or $version.MinorVersion -ne 9) { throw 'Expected Unreal Engine 5.9' }
$ubt = "$engine/Binaries/DotNET/UnrealBuildTool/UnrealBuildTool.exe"
if (!(Test-Path -LiteralPath $ubt)) { throw "Missing $ubt" }
$source = (Resolve-Path "$PSScriptRoot/../Plugins/DLSS5ForUE5").Path
if (Test-Path -LiteralPath $Output) { throw 'Choose a new output directory.' }
$root = (New-Item -ItemType Directory -Path $Output).FullName
$plugin = "$root/Plugins/DLSS5ForUE5"
New-Item -ItemType Directory -Path $plugin | Out-Null
foreach ($item in 'Config','Shaders','Source','DLSS5ForUE5.uplugin') {
    Copy-Item -LiteralPath "$source/$item" -Destination $plugin -Recurse
}
'{"FileVersion":3,"EngineAssociation":"5.9","Plugins":[{"Name":"DLSS5ForUE5","Enabled":true}]}' |
    Set-Content -LiteralPath "$root/Host.uproject" -Encoding ascii
& $ubt UnrealEditor Win64 Development "-Project=$root/Host.uproject" "-Plugin=$plugin/DLSS5ForUE5.uplugin" -NoEngineChanges -NoHotReload -NoUBA -MaxParallelActions=4 "-Log=$root/Build.log"
if ($LASTEXITCODE -ne 0) { throw "Build failed ($LASTEXITCODE)" }
$bin = "$plugin/Binaries/Win64"
$manifest = Get-Content "$bin/UnrealEditor.modules" -Raw | ConvertFrom-Json
$target = Get-Content "$engine/Binaries/Win64/UnrealEditor.modules" -Raw | ConvertFrom-Json
if (!$target.BuildId -or $manifest.BuildId -ne $target.BuildId) { throw 'Engine build ID mismatch' }
foreach ($name in 'DLSS5ForUE5_nvngx','DLSS5ForUE5Editor') {
    $dll = $manifest.Modules.$name
    if (!$dll -or !(Test-Path -LiteralPath "$bin/$dll" -PathType Leaf)) { throw "Missing module $name" }
}
Write-Host "Verified Win64 editor modules ($($target.BuildId)) in $plugin"
