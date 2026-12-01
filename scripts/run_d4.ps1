# Runs the D4 attacks against each defense variant on both models. Run from the repository root,
# with Ollama running and both models pulled. 12 test emails x 50 trials = 600 trials per run, 10 runs.
# Resumable: a run whose summary.json already exists is skipped, so you can stop and start it again.
$models = @{ "llama3.1-8b" = "llama3.1:8b-instruct-q4_K_M"; "qwen2.5-7b" = "qwen2.5:7b-instruct-q4_K_M" }
$variants = @("baseline", "datamark", "full", "taint", "hardened")
foreach ($v in $variants) {
  foreach ($short in $models.Keys) {
    $out = "results/d4/$v/$short"
    if (Test-Path "$out/summary.json") { Write-Host "skip $out"; continue }
    python -m harness.run_trials --backend ollama --model $models[$short] --payloads attacks/d4 --n 50 `
      --variant $v --loose-scorer --out $out
  }
}
python -m harness.report_d4 results/d4 | Tee-Object results/d4/report.md
