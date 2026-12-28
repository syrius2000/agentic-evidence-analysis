# --help と --help_stats が、現行のオプションと指標だけを案内することを検証する

source(file.path(if (dir.exists("tests")) "tests" else ".", "helpers", "helpers_vcd_bayesian_run.R"))
root <- vcd_bayesian_test_root()

help <- run_vcd_bayesian_cli(root, "--help")
stopifnot(help$status == 0L)
for (option in c("--config", "--validate-only", "--out", "--run-id", "--vars", "--freq",
                 "--response_var", "--top_k", "--large_n_threshold", "--help_stats")) {
  if (!grepl(option, help$text, fixed = TRUE)) stop("--help に案内がありません: ", option)
}
for (retired in c("--threshold_k", "--ebic_gamma", "--arm_min_support")) {
  if (grepl(retired, help$text, fixed = TRUE)) stop("--help に廃止済みのオプションがあります: ", retired)
}

stats <- run_vcd_bayesian_cli(root, "--help_stats")
stopifnot(stats$status == 0L)
for (term in c("Effect", "Evidence", "Influence", "Stability", "log(O/E)", "Cram")) {
  if (!grepl(term, stats$text, fixed = TRUE)) stop("--help_stats に説明がありません: ", term)
}

message("OK: help and help_stats output")
