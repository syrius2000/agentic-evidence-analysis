# vcd-bayesian-evidence-analysis の実行入口の契約
# （旧 arm_warning_cli_fail / threshold_large_viz / vars_freq_fei のうち、現行でも有効な部分）

source(file.path(if (dir.exists("tests")) "tests" else ".", "helpers", "helpers_vcd_bayesian_run.R"))
root <- vcd_bayesian_test_root()
td <- vcd_bayesian_test_out(root, "cli_contracts_")
on.exit(unlink(td, recursive = TRUE), add = TRUE)

expect_failure <- function(label, args, pattern) {
  res <- run_vcd_bayesian_cli(root, args)
  if (res$status == 0L) stop(label, ": 非ゼロ終了になりません")
  if (!grepl(pattern, res$text, fixed = TRUE)) stop(label, ": 想定した理由が出ません\n", res$text)
}

ucb <- file.path(root, "examples/ucb_admissions.csv")
expect_failure("設定なし", c("--out", td), "--config")
expect_failure("入力なし", c("--input", file.path(td, "missing.csv"), "--out", td), "入力ファイルが見つかりません")
expect_failure("空の run-id", c("--input", ucb, "--out", td, "--run-id", ""), "無効な --run-id")
outside <- tempfile("vcd_bay_outside_")
expect_failure("namespace外の出力先", c("--input", ucb, "--out", outside), "OUTPUT_ROOT_OUTSIDE_SKILL_NAMESPACE")
stopifnot(!file.exists(outside))
stopifnot(length(list.files(td, pattern = "^run_")) == 0L)

# 既定と違う度数列名、空白入りの --vars を正しく読む
df <- utils::read.csv(ucb)
names(df)[names(df) == "Freq"] <- "Count"
csv <- file.path(td, "count.csv")
utils::write.csv(df, csv, row.names = FALSE)
res <- run_vcd_bayesian_cli(root, c(
  "--input", csv, "--out", td, "--run-id", "vars_freq", "--vars", "Dept, Gender, Admit", "--freq", "Count"
))
if (res$status != 0L) stop(res$text)
by_cli <- jsonlite::fromJSON(file.path(td, "run_vars_freq", "evidence_results.json"))
stopifnot(identical(by_cli$input_summary$variables, c("Dept", "Gender", "Admit")))
stopifnot(by_cli$input_summary$total_n == sum(df$Count))

# 大標本モードは総度数が閾値を超えたときだけ有効になる
n <- sum(df$Count)
for (threshold in c(n - 1, n)) {
  id <- paste0("large_n_", threshold)
  run <- run_vcd_bayesian_config(root, td, id, large_n_threshold = threshold)
  stopifnot(identical(run$results$input_summary$large_sample_mode, n > threshold))
}

message("OK: CLI failure, vars/freq and large-sample contracts")
