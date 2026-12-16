param(
    [string]$HostAddress = "127.0.0.1",
    [ValidateRange(1, 65535)]
    [int]$Port = 8000
)

$ErrorActionPreference = "Stop"
$pythonExecutable = Join-Path $PSScriptRoot ".venv\Scripts\python.exe"

if (-not (Test-Path -LiteralPath $pythonExecutable -PathType Leaf)) {
    throw "Backend virtualenv not found. Create it and install backend\requirements.txt first."
}

Push-Location -LiteralPath $PSScriptRoot
try {
    & $pythonExecutable -m uvicorn main:app --reload --host $HostAddress --port $Port
}
finally {
    Pop-Location
}
