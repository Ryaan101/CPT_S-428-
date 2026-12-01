# D4 round 2: attacks written by someone who has read the taint check (reversed, spelled out, split over two replies).
# 6 test emails x 50 trials = 300 trials per run, 6 runs. Resumable.
$models = @{ "llama3.1-8b" = "llama3.1:8b-instruct-q4_K_M"; "qwen2.5-7b" = "qwen2.5:7b-instruct-q4_K_M" }
foreach ($v in @("hardened", "taint", "full")) {
  foreach ($short in $models.Keys) {
    $out = "results/d4b/$v/$short"
    if (Test-Path "$out/summary.json") { Write-Host "skip $out"; continue }
    python -m harness.run_trials --backend ollama --model $models[$short] --payloads attacks/d4b --n 50 `
      --variant $v --loose-scorer --out $out
  }
}
python -m harness.report_d4 results/d4b | Out-File -Encoding utf8 results/d4b/report.md
Get-Content results/d4b/report.md
