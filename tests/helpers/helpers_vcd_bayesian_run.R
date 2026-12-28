# vcd-bayesian-evidence-analysis の Pass 1 を、Skillのnamespace内の一時フォルダで実行するヘルパー

vcd_bayesian_test_root <- function() {
  root <- normalizePath(".", winslash = "/", mustWork = TRUE)
  if (!file.exists(file.path(root, ".agents")) && identical(basename(root), "tests")) root <- dirname(root)
  root
}

# 出力rootは evidence_runs/vcd_bayesian/ 配下に限られる。呼び出し側で on.exit により消すこと
vcd_bayesian_test_out <- function(root, prefix) {
  out <- file.path(root, "evidence_runs", "vcd_bayesian", basename(tempfile(prefix)))
  dir.create(out, recursive = TRUE)
  out
}

run_vcd_bayesian_cli <- function(root, args) {
  script <- file.path(root, ".agents/skills/vcd-bayesian-evidence-analysis/templates/analysis.R")
  out <- suppressWarnings(system2("Rscript", shQuote(c(script, args)), stdout = TRUE, stderr = TRUE))
  status <- attr(out, "status")
  list(status = if (is.null(status)) 0L else as.integer(status), text = paste(out, collapse = "\n"))
}

# 設定を書いて Pass 1 を実行し、run フォルダと結果JSONを返す
run_vcd_bayesian_config <- function(root, out_root, run_id, ...) {
  config <- utils::modifyList(list(
    input = "examples/ucb_admissions.csv", vars = c("Dept", "Gender", "Admit"), freq = "Freq",
    output_dir = out_root, run_id = run_id
  ), list(...))
  path <- file.path(out_root, paste0(run_id, ".json"))
  jsonlite::write_json(config, path, auto_unbox = TRUE)
  res <- run_vcd_bayesian_cli(root, c("--config", path))
  if (res$status != 0L) stop("Pass 1 が失敗しました:\n", res$text, call. = FALSE)
  run_dir <- file.path(out_root, paste0("run_", substr(run_id, 1L, 16L)))
  list(run_dir = run_dir, results = jsonlite::fromJSON(file.path(run_dir, "evidence_results.json")))
}
