# vcd-categorical-analysis の analysis.R を、Pass 0 の来歴を付けた確定設定で実行するヘルパー
# 呼び出し側で .agents/shared/pass0_contract.R を読み込み、作業フォルダをリポジトリ直下にしておくこと
# out_base は evidence_runs/vcd_categorical/ 配下に作り、呼び出し側で消すこと
run_two_way_canonical <- function(out_base, id, lines, vars, freq = "Freq", input_mode = "aggregated", env = character()) {
  input <- file.path(out_base, paste0(id, ".csv"))
  writeLines(lines, input)
  config_sha <- compute_canonical_config_sha256(
    vars = vars, freq = freq, input_mode = input_mode, prior_alpha = 0.5, practical_delta = NULL
  )
  inspection <- file.path(out_base, paste0(id, "_inspection.json"))
  jsonlite::write_json(list(
    contract_version = "1.0", inspection_status = "ready", input_sha256 = pass0_sha256_file(input),
    candidate_variables = vars, detected_freq = freq, approved_config = list(canonical_config_sha256 = config_sha)
  ), inspection, auto_unbox = TRUE)
  config <- list(input = input, vars = vars, freq = freq, input_mode = input_mode, pass0_provenance = list(
    contract_version = "1.0", inspection_results = inspection,
    inspection_results_sha256 = pass0_sha256_file(inspection), input_sha256 = pass0_sha256_file(input),
    finalized_at_jst = "2026-12-29 08:00", target_skill = "vcd-categorical-analysis",
    canonical_config_sha256 = config_sha
  ))
  config_path <- file.path(out_base, paste0(id, "_config.json"))
  jsonlite::write_json(config, config_path, auto_unbox = TRUE)
  out <- file.path(out_base, id)
  c(run_two_way_cli(c("--config", config_path, "--out", out), env), list(
    run = grep("^run_", list.files(out), value = TRUE), out = out
  ))
}

run_two_way_cli <- function(args, env = character()) {
  text <- suppressWarnings(system2("Rscript", shQuote(c(
    ".agents/skills/vcd-categorical-analysis/templates/analysis.R", args
  )), stdout = TRUE, stderr = TRUE, env = env))
  status <- attr(text, "status")
  list(status = if (is.null(status)) 0L else status, text = paste(text, collapse = "\n"))
}
