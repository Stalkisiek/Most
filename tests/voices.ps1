$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Speech

# Generate the Polish speech samples from English prompts using the local model.
$python = Join-Path $PSScriptRoot '..\.venv\Scripts\python.exe'
$prompts = @'
import json
from engine import Engine

engine = Engine()
try:
    engine.start()
    print(json.dumps([
        engine.translate("Good morning, can we reschedule our meeting for tomorrow morning?", "en"),
        engine.translate("Yes, thank you very much.", "en"),
    ]))
finally:
    engine.close()
'@
Push-Location (Join-Path $PSScriptRoot '..')
try {
    $output = $prompts | & $python -
    if ($LASTEXITCODE -ne 0) { throw 'Failed to generate Polish test phrases. Run Repair.cmd first.' }
    $polish = $output | ConvertFrom-Json
} finally {
    Pop-Location
}
foreach ($line in @(
    @("Paulina", $polish[0], "pl"),
    @("Zira", "Of course. Would ten o'clock work for you?", "en"),
    @("Paulina", $polish[1], "pl2"),
    @("Zira", "Please send the invoice by Friday.", "en2")
)) {
    $s = New-Object System.Speech.Synthesis.SpeechSynthesizer
    try {
        $s.SelectVoice("Microsoft " + $line[0] + " Desktop")
        $s.SetOutputToWaveFile((Join-Path $PSScriptRoot ($line[2] + ".wav")))
        $s.Speak($line[1])
    } finally { $s.Dispose() }
}
