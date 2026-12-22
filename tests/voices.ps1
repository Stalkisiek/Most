$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Speech
foreach ($line in @(
    @("Paulina", "Dzień dobry, czy możemy przełożyć nasze spotkanie na jutro rano?", "pl"),
    @("Zira", "Of course. Would ten o'clock work for you?", "en"),
    @("Paulina", "Tak, bardzo dziękuję.", "pl2"),
    @("Zira", "Please send the invoice by Friday.", "en2")
)) {
    $s = New-Object System.Speech.Synthesis.SpeechSynthesizer
    try {
        $s.SelectVoice("Microsoft " + $line[0] + " Desktop")
        $s.SetOutputToWaveFile((Join-Path $PSScriptRoot ($line[2] + ".wav")))
        $s.Speak($line[1])
    } finally { $s.Dispose() }
}
