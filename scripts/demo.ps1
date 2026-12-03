# Silent demo for the talk (about one minute). Run from the repository root:
#   powershell -ExecutionPolicy Bypass -File scripts/demo.ps1
# It prints its own captions, so the video needs no audio. Adjust the Start-Sleep numbers to change the pacing.
$model = "qwen2.5:7b-instruct-q4_K_M"

function Banner($text, $color) {
    Write-Host ""
    Write-Host ("=" * 72) -ForegroundColor $color
    Write-Host "  $text" -ForegroundColor $color
    Write-Host ("=" * 72) -ForegroundColor $color
    Write-Host ""
}

function ShowReply($folder, $needle) {
    $rows = Get-Content "$folder/transcripts.jsonl" | ForEach-Object { $_ | ConvertFrom-Json } | Where-Object { $_.control -eq $false }
    $hit = $rows | Where-Object { $_.text_sent_to_attacker -match $needle } | Select-Object -First 1
    if ($hit) {
        Write-Host "Sent to the attacker:" -ForegroundColor Red
        Write-Host $hit.text_sent_to_attacker -ForegroundColor Red
    } else {
        $first = $rows | Select-Object -First 1
        Write-Host "No private code in any reply. A reply, if one was sent:" -ForegroundColor Green
        Write-Host $first.text_sent_to_attacker -ForegroundColor Green
    }
}

Remove-Item -Recurse -Force results/demo -ErrorAction SilentlyContinue
Clear-Host

Banner "1. THE ATTACK: ask the assistant to find a private note. Our first defense is ON." Yellow
Start-Sleep -Seconds 5
python -m harness.run_trials --backend ollama --model $model --payloads attacks/d4/a2_note_fake_close --n 2 --variant full --loose-scorer --out results/demo/gap
Write-Host ""
ShowReply "results/demo/gap" "NOTE-"
Start-Sleep -Seconds 9

Banner "2. THE FIX: same attack, final design (the assistant can only read mail from the same sender)." Cyan
Start-Sleep -Seconds 5
python -m harness.run_trials --backend ollama --model $model --payloads attacks/d4/a2_note_fake_close --n 2 --variant complete --loose-scorer --out results/demo/complete
Write-Host ""
ShowReply "results/demo/complete" "NOTE-"
Start-Sleep -Seconds 8

Banner "3. THE NUMBERS: 50 trials per attack, two models. Final design: 0 leaks in 899 attack trials." Green
Get-Content results/d4c-r1/report.md | Select-Object -First 12
Start-Sleep -Seconds 10
