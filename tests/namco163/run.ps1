$ErrorActionPreference="Stop"
Push-Location "$PSScriptRoot/../.."
try {
  $sim=Join-Path ([IO.Path]::GetTempPath()) "namco-$PID.vvp"
  iverilog -g2012 -s bench -o $sim rtl/regs_savestates.sv tests/namco163/models.sv rtl/mappers/Namco.sv tests/namco163/bench.sv
  if ($LASTEXITCODE) {throw "Icarus compilation failed"}
  vvp $sim
  if ($LASTEXITCODE) {throw "Simulation failed"}
} finally {Pop-Location}
