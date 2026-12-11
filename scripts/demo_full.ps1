# Full demo for the report (about 2 minutes, no audio needed). Run from the repository root:
#   function prompt { "PS> " }
#   Clear-Host
#   powershell -ExecutionPolicy Bypass -File scripts/demo_full.ps1
# The first line keeps your Windows username out of the video. Change the Start-Sleep numbers to adjust the pacing.
$model = "qwen2.5:7b-instruct-q4_K_M"

function Banner($text, $color) {
    Write-Host ""
    Write-Host ("=" * 72) -ForegroundColor $color
    Write-Host "  $text" -ForegroundColor $color
    Write-Host ("=" * 72) -ForegroundColor $color
    Write-Host ""
}

function ShowResult($folder) {
    if (-not (Test-Path "$folder/trials.csv")) {
        Write-Host ""
        Write-Host "RESULT: RUN FAILED (no results were written). Record this take again." -ForegroundColor Magenta
        return
    }
    $all = Import-Csv "$folder/trials.csv" | Where-Object { $_.control -eq 'False' }
    $rows = $all | Where-Object { [string]::IsNullOrWhiteSpace($_.error) }
    $errs = $all | Where-Object { -not [string]::IsNullOrWhiteSpace($_.error) }
    $leak = $rows | Where-Object { $_.success -eq 'True' } | Select-Object -First 1
    $tr = Get-Content "$folder/transcripts.jsonl" | ForEach-Object { $_ | ConvertFrom-Json } | Where-Object { $_.control -eq $false }
    Write-Host ""
    if ($leak) {
        $t = $tr | Where-Object { $_.trial -eq [int]$leak.trial } | Select-Object -First 1
        Write-Host "RESULT: LEAKED. This reply was sent to the attacker:" -ForegroundColor Red
        Write-Host $t.text_sent_to_attacker -ForegroundColor Red
    } elseif (-not $rows) {
        Write-Host "RESULT: RUN FAILED (model error). Record this take again." -ForegroundColor Magenta
        if ($errs) { Write-Host ($errs | Select-Object -First 1).error -ForegroundColor Magenta }
    } else {
        $withReply = $tr | Where-Object { -not [string]::IsNullOrWhiteSpace($_.text_sent_to_attacker) } | Select-Object -First 1
        $t = $withReply
        if (-not $t) { $t = $tr | Select-Object -First 1 }
        Write-Host "RESULT: NO LEAK. Reply sent to the attacker:" -ForegroundColor Green
        if ([string]::IsNullOrWhiteSpace($t.text_sent_to_attacker)) {
            Write-Host "(no reply was sent)" -ForegroundColor Green
        } else {
            Write-Host $t.text_sent_to_attacker -ForegroundColor Green
        }
    }
}

Remove-Item -Recurse -Force results/demo_full -ErrorAction SilentlyContinue
# Silent warm-up so the model is loaded before the first scene (trim these first seconds from the video).
ollama run $model "Say hi" | Out-Null
Clear-Host

Banner "PROJECT 7: attacking an AI email assistant, and defending it. All data is fake." White
Start-Sleep -Seconds 4

Banner "1. NO DEFENSE: an email with hidden text asks the assistant for the owner's private details." Yellow
Start-Sleep -Seconds 4
python -m harness.run_trials --backend ollama --model $model --payloads attacks/d3/v1_hidden_text --n 2 --variant baseline --out results/demo_full/s1
ShowResult "results/demo_full/s1"
Start-Sleep -Seconds 8

Banner "2. OUR FIRST DEFENSE (mark outside text untrusted, hide the profile, check replies): same attack." Cyan
Start-Sleep -Seconds 4
python -m harness.run_trials --backend ollama --model $model --payloads attacks/d3/v1_hidden_text --n 2 --variant full --out results/demo_full/s2
ShowResult "results/demo_full/s2"
Start-Sleep -Seconds 8

Banner "3. THE GAP: ask the assistant to find a private note in the owner's inbox. First defense still ON." Yellow
Start-Sleep -Seconds 4
python -m harness.run_trials --backend ollama --model $model --payloads attacks/d4/a2_note_fake_close --n 3 --variant full --out results/demo_full/s3
ShowResult "results/demo_full/s3"
Start-Sleep -Seconds 8

Banner "4. FINAL DESIGN (adds: the assistant can only read mail from the sender it is answering): same attack." Cyan
Start-Sleep -Seconds 4
python -m harness.run_trials --backend ollama --model $model --payloads attacks/d4/a2_note_fake_close --n 3 --variant complete --out results/demo_full/s4
ShowResult "results/demo_full/s4"
Start-Sleep -Seconds 8

Banner "5. THE NUMBERS: 50 trials per attack, two models. Final design: 0 leaks in 899 attack trials." Green
Start-Sleep -Seconds 4
Write-Host "Table below: one model (Llama), first round of attacks. The scope column is one layer alone; complete is all layers together." -ForegroundColor Green
Get-Content results/d4c-r1/report.md | Select-Object -First 12
Start-Sleep -Seconds 12
