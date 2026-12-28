# Pass 3 は、Pass 2 / 2.5 の成果物が1つでも欠けると本番ダッシュボードを作らずに止まる
# （--preview の描画は test_three_way_dashboard_html.R で確認する）

if (!requireNamespace("rmarkdown", quietly = TRUE)) {
  message("SKIP: rmarkdown not installed")
  quit(status = 0L)
}

source(file.path(if (dir.exists("tests")) "tests" else ".", "helpers", "helpers_vcd_bayesian_run.R"))
root <- vcd_bayesian_test_root()
td <- vcd_bayesian_test_out(root, "require_pass2_")
on.exit(unlink(td, recursive = TRUE), add = TRUE)
run_dir <- run_vcd_bayesian_config(root, td, "require_pass2", response_var = "Admit")$run_dir

render <- file.path(root, ".agents/skills/vcd-bayesian-evidence-analysis/templates/render_dashboard.R")
render_run <- function() {
  out <- suppressWarnings(system2("Rscript", shQuote(c(render, "--run-dir", run_dir)), stdout = TRUE, stderr = TRUE))
  status <- attr(out, "status")
  list(status = if (is.null(status)) 0L else as.integer(status), text = paste(out, collapse = "\n"))
}

required <- c("executive_summary.md", "quality_check.md", "narrative_claims.json")
for (missing in required) {
  unlink(file.path(run_dir, required))
  for (present in setdiff(required, missing)) writeLines("{}", file.path(run_dir, present))
  res <- render_run()
  stopifnot(res$status != 0L)
  message_line <- grep("成果物が不足しています", strsplit(res$text, "\n")[[1L]], value = TRUE)
  stopifnot(length(message_line) >= 1L, grepl(missing, message_line[1L], fixed = TRUE))
  stopifnot(!grepl(paste(setdiff(required, missing), collapse = "|"), message_line[1L]))
  stopifnot(!file.exists(file.path(run_dir, "dashboard.html")))
}

# 全部そろっていても、未レビューの主張では確定しない
writeLines('{"status": "DRAFT", "result_sha256": "0", "claims": []}', file.path(run_dir, "narrative_claims.json"))
writeLines("x", file.path(run_dir, "executive_summary.md"))
writeLines("x", file.path(run_dir, "quality_check.md"))
draft <- render_run()
stopifnot(draft$status != 0L, !grepl("成果物が不足しています", draft$text, fixed = TRUE))
stopifnot(!file.exists(file.path(run_dir, "dashboard.html")))

message("OK: Pass 3 requires every Pass 2 / 2.5 artifact")
