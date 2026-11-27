# Roda a suíte de testes no Windows.
# Uso:  $env:GODOT = "C:\caminho\Godot_v4.5.1-stable_win64_console.exe"; .\scripts\run_tests.ps1
# Opcional: .\scripts\run_tests.ps1 movement   (filtra arquivos/testes pelo nome)
param([string]$Filtro = "")
$godot = if ($env:GODOT) { $env:GODOT } else { "godot" }
$root = Split-Path -Parent $PSScriptRoot
$extra = @()
if ($Filtro -ne "") { $extra = @("--", "--filtro=$Filtro") }
& $godot --path $root --headless --import | Out-Null
& $godot --path $root --headless --fixed-fps 60 res://tests/run_tests.tscn @extra
exit $LASTEXITCODE
