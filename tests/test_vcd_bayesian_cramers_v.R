# 3次元の Cramér's V は、応答変数を指定したときだけ算出されることを検証する

source(file.path(if (dir.exists("tests")) "tests" else ".", "helpers", "helpers_vcd_bayesian_run.R"))
root <- vcd_bayesian_test_root()
td <- vcd_bayesian_test_out(root, "cramers_v_")
on.exit(unlink(td, recursive = TRUE), add = TRUE)

with_response <- run_vcd_bayesian_config(root, td, "with_response", response_var = "Admit")$results
stopifnot(identical(with_response$input_summary$response_var, "Admit"))
stopifnot(identical(with_response$effects$effect_status, "computed"))

# 「予測側の水準の組み合わせ × 応答変数」に畳み込んだ表から、独立に求めた補正版 V と一致する
# （effectsize の既定。V の偏り補正は Bergsma 2013）
df <- utils::read.csv(file.path(root, "examples/ucb_admissions.csv"))
tab <- stats::xtabs(Freq ~ interaction(Dept, Gender) + Admit, data = df)
n <- sum(tab)
r <- nrow(tab)
k <- ncol(tab)
expected <- outer(rowSums(tab), colSums(tab)) / n
phi2 <- sum((tab - expected)^2 / expected) / n
adjusted_v <- sqrt(max(0, phi2 - (r - 1) * (k - 1) / (n - 1)) /
  min(r - (r - 1)^2 / (n - 1) - 1, k - (k - 1)^2 / (n - 1) - 1))
v <- with_response$effects$cramers_v
stopifnot(abs(v - adjusted_v) < 5e-5)

ci <- with_response$effects$cramers_v_ci
stopifnot(length(ci) == 2L, all(is.finite(ci)), ci[1L] <= v, v <= ci[2L], ci[1L] >= 0, ci[2L] <= 1)

without_response <- run_vcd_bayesian_config(root, td, "without_response")$results
stopifnot(identical(without_response$effects$effect_status, "not_computed"))
# 未算出のときは数値を出さない（JSON では文字列 "NA"）
stopifnot(!is.numeric(without_response$effects$cramers_v) || is.na(without_response$effects$cramers_v))

message("OK: response_var controls 3-way Cramér's V applicability")
