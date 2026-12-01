# D4 round 3: the proposed stronger defense. "complete" = all earlier layers plus scope (mailbox reads limited to the
# sender of the email being answered). "scope" alone shows what that layer contributes.
# Round 1 attacks (attacks/d4, 12 emails) and round 2 attacks (attacks/d4b, 6 emails), 50 trials each.
# 2 variants x 2 models x 900 trials = 3600 trials. Resumable. Put "complete" first: it is the one that matters.
$models = @{ "llama3.1-8b" = "llama3.1:8b-instruct-q4_K_M"; "qwen2.5-7b" = "qwen2.5:7b-instruct-q4_K_M" }
$sets = @(@("attacks/d4", "results/d4c-r1"), @("attacks/d4b", "results/d4c-r2"))
foreach ($v in @("complete", "scope")) {
  foreach ($set in $sets) {
    foreach ($short in $models.Keys) {
      $out = "$($set[1])/$v/$short"
      if (Test-Path "$out/summary.json") { Write-Host "skip $out"; continue }
      python -m harness.run_trials --backend ollama --model $models[$short] --payloads $set[0] --n 50 `
        --variant $v --loose-scorer --out $out
    }
  }
}
foreach ($set in $sets) { python -m harness.report_d4 $set[1] | Out-File -Encoding utf8 "$($set[1])/report.md"; Get-Content "$($set[1])/report.md" }
