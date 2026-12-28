# =============================================================================
# test_conditional_rank_reproducibility.R
# 条件付きセル順位再現性評価 (Conditional Rank Reproducibility) 受入・単体テスト
# =============================================================================

suppressPackageStartupMessages({
  library(testthat)
  library(jsonlite)
})

script_dir <- file.path(getwd(), ".agents/skills/vcd-bayesian-evidence-analysis/templates")
source(file.path(getwd(), ".agents/shared/run_scope.R"))
source(file.path(script_dir, "pass1_compute.R"))
source(file.path(script_dir, "config_validation.R"))

ucb_path <- file.path(getwd(), "examples/ucb_admissions.csv")
ucb_df <- read.csv(ucb_path, stringsAsFactors = FALSE)
vars_3way <- c("Dept", "Gender", "Admit")
flo_ucb <- list(
  Dept = c("A", "B", "C", "D", "E", "F"),
  Gender = c("Male", "Female"),
  Admit = c("Admitted", "Rejected")
)

# -----------------------------------------------------------------------------
# TC-01: UCB Admissions におけるシード固定完全一致および M5 実測セル数検証 (F-CRR-001)
# -----------------------------------------------------------------------------
test_that("TC-01: UCB Admissions における M5 実測セル数 (eligible=13, quarantined=11) とシード固定完全一致、status=COMPUTED", {
  fits <- fit_all_poisson_models(ucb_df, vars_3way, "Freq")
  multi_diag <- compute_multi_baseline_diagnostics(ucb_df, vars_3way, "Freq", fits, c("M1", "M5"), large_n_threshold = 2000)

  m5_counts <- multi_diag$M5$counts
  expect_equal(m5_counts$regular_cells, 13L)
  expect_equal(m5_counts$quarantined_cells, 11L)
  expect_equal(m5_counts$total_cells, 24L)

  crr_cfg <- list(
    enabled = TRUE,
    target_baseline_model = "M5",
    target_metric = "abs_log_oe",
    top_k = 5L,
    iterations = 500L,
    seed = 20260912L
  )

  res1 <- compute_conditional_rank_reproducibility(
    df = ucb_df,
    vars = vars_3way,
    freq_col = "Freq",
    factor_levels_order = flo_ucb,
    crr_config = crr_cfg,
    baseline_diagnostics = multi_diag$M5$cell_table
  )

  # F-CRR-001: 正常通過時は仕様上 COMPUTED
  expect_identical(res1$status, "COMPUTED")
  expect_true(res1$quality_gate$passed)
  expect_equal(res1$quality_gate$valid_rate, 1.0)
  expect_equal(res1$estimand_conditioning$eligible_cell_count, 13L)
  expect_equal(res1$estimand_conditioning$quarantined_cell_count, 11L)
  expect_equal(length(res1$cells), 13L)

  # シード固定再現性（同一シードで再実行し全項目完全一致）
  res2 <- compute_conditional_rank_reproducibility(
    df = ucb_df,
    vars = vars_3way,
    freq_col = "Freq",
    factor_levels_order = flo_ucb,
    crr_config = crr_cfg,
    baseline_diagnostics = multi_diag$M5$cell_table
  )

  expect_equal(res1, res2)

  # MCSEの妥当性確認 (0 <= MCSE <= 0.5 / sqrt(500))
  max_mcse <- 0.5 / sqrt(500)
  for (cell in res1$cells) {
    p_hat <- cell$top_k_selection_frequency_among_regular_cells$estimate
    mcse_val <- cell$top_k_selection_frequency_among_regular_cells$mcse
    expect_true(p_hat >= 0.0 && p_hat <= 1.0)
    expect_true(mcse_val >= 0.0 && mcse_val <= max_mcse + 1e-4)
  }
})

# -----------------------------------------------------------------------------
# TC-02: 閉形式モデル再推定と GLM 最尤解の同値性、0.5 補正、丸め前倍精度による元順位不変性 (F-CRR-002)
# -----------------------------------------------------------------------------
test_that("TC-02: M1/M5 閉形式再推定と stats::glm の同値性、0.5 補正、丸め前倍精度による順位不変性", {
  I <- length(flo_ucb$Dept)
  J <- length(flo_ucb$Gender)
  K_dim <- length(flo_ucb$Admit)

  grid <- expand.grid(Dept = flo_ucb$Dept, Gender = flo_ucb$Gender, Admit = flo_ucb$Admit, stringsAsFactors = FALSE)
  grid$id <- seq_len(nrow(grid))
  merged <- merge(grid, ucb_df, by = c("Dept", "Gender", "Admit"), sort = FALSE)
  merged <- merged[order(merged$id), ]
  y_obs <- merged$Freq
  total_n <- sum(y_obs)
  counts_arr <- array(y_obs, dim = c(I, J, K_dim))

  # M1 閉形式 vs GLM
  mu_m1_closed <- refit_m1_closed_form(counts_arr, I, J, K_dim, total_n)
  glm_m1 <- glm(Freq ~ Dept + Gender + Admit, data = merged, family = poisson)
  mu_m1_glm <- unname(fitted(glm_m1))
  expect_equal(mu_m1_closed, mu_m1_glm, tolerance = 1e-6)

  # M5 閉形式 vs GLM
  mu_m5_closed <- refit_m5_closed_form(counts_arr, I, J, K_dim)
  glm_m5 <- glm(Freq ~ Dept:Gender + Dept:Admit, data = merged, family = poisson)
  mu_m5_glm <- unname(fitted(glm_m5))
  expect_equal(mu_m5_closed, mu_m5_glm, tolerance = 1e-6)

  # ゼロ観測度数に対する 0.5 連続性補正の有限性検証
  y_zero <- y_obs
  y_zero[1] <- 0
  mu_sample <- mu_m5_closed
  metric_zero <- ifelse(y_zero > 0, abs(log(y_zero / mu_sample)), abs(log(0.5 / mu_sample)))
  expect_true(is.finite(metric_zero[1]))
  expect_equal(metric_zero[1], abs(log(0.5 / mu_sample[1])))
  expect_true(metric_zero[1] > 0)

  # F-CRR-002 検証: 表示用丸め済み Expected の改変に対して CRR 基準順位が不変であること
  fits <- fit_all_poisson_models(ucb_df, vars_3way, "Freq")
  multi_diag <- compute_multi_baseline_diagnostics(ucb_df, vars_3way, "Freq", fits, "M5", large_n_threshold = 2000)
  orig_diag_table <- multi_diag$M5$cell_table

  # 表示用 Expected を極端に粗く丸めた（整数への丸め）テーブルを作成
  corrupted_diag_table <- orig_diag_table
  corrupted_diag_table$Expected <- round(corrupted_diag_table$Expected, 0)

  crr_cfg <- list(
    enabled = TRUE,
    target_baseline_model = "M5",
    target_metric = "abs_log_oe",
    top_k = 5L,
    iterations = 50L,
    seed = 20260912L
  )

  res_from_orig <- compute_conditional_rank_reproducibility(
    df = ucb_df,
    vars = vars_3way,
    freq_col = "Freq",
    factor_levels_order = flo_ucb,
    crr_config = crr_cfg,
    baseline_diagnostics = orig_diag_table
  )

  res_from_corrupted <- compute_conditional_rank_reproducibility(
    df = ucb_df,
    vars = vars_3way,
    freq_col = "Freq",
    factor_levels_order = flo_ucb,
    crr_config = crr_cfg,
    baseline_diagnostics = corrupted_diag_table
  )

  # 表示用 Expected の改変に関わらず、CRR は丸め前倍精度 fitted values から計算するため完全一致する
  expect_equal(res_from_orig$cells, res_from_corrupted$cells)

  # F-CRR-002: 閉形式解が失敗するケース（M1/M5 以外のモデル指定等）でフォールバックせず安全に HOLD されること
  crr_cfg_fail <- crr_cfg
  crr_cfg_fail$target_baseline_model <- "M9" # M9 は閉形式解の対象外
  res_refit_failed <- compute_conditional_rank_reproducibility(
    df = ucb_df,
    vars = vars_3way,
    freq_col = "Freq",
    factor_levels_order = flo_ucb,
    crr_config = crr_cfg_fail,
    baseline_diagnostics = orig_diag_table
  )
  expect_identical(res_refit_failed$status, "MODEL_REFIT_FAILED")
  expect_true(grepl("閉形式再推定が失敗.*したため", res_refit_failed$hold_reason))
  expect_null(res_refit_failed$cells)
  expect_false(res_refit_failed$quality_gate$passed)
})

# -----------------------------------------------------------------------------
# TC-03: 一次・二次入力境界の厳格な検証および quality_gate_minimum_valid_rate の事前拒否 (F-CRR-003)
# -----------------------------------------------------------------------------
test_that("TC-03: 入力境界エラーの検知、および quality_gate_minimum_valid_rate の事前拒否契約", {
  crr_base <- list(
    enabled = TRUE,
    target_baseline_model = "M5",
    target_metric = "abs_log_oe",
    top_k = 5L,
    iterations = 100L,
    seed = 20260912L
  )

  # 1. 2変数指定での拒否
  err_2way <- validate_conditional_rank_reproducibility_data(
    crr = crr_base,
    df = ucb_df,
    vars = c("Dept", "Gender"),
    freq_col = "Freq",
    factor_levels_order = flo_ucb
  )
  expect_true(any(grepl("3変数", err_2way)))

  # 2. 不完全格子（1行削除して23行）
  ucb_incomplete <- ucb_df[-1L, ]
  err_incomp <- validate_conditional_rank_reproducibility_data(
    crr = crr_base,
    df = ucb_incomplete,
    vars = vars_3way,
    freq_col = "Freq",
    factor_levels_order = flo_ucb
  )
  expect_true(any(grepl("完全セル格子ではありません", err_incomp)))

  # 3. 重複セル
  ucb_dup <- rbind(ucb_df, ucb_df[1L, ])
  err_dup <- validate_conditional_rank_reproducibility_data(
    crr = crr_base,
    df = ucb_dup,
    vars = vars_3way,
    freq_col = "Freq",
    factor_levels_order = flo_ucb
  )
  expect_true(any(grepl("完全セル格子ではありません|重複したセル", err_dup)))

  # 4. 非整数度数
  ucb_float <- ucb_df
  ucb_float$Freq[1] <- 10.5
  err_float <- validate_conditional_rank_reproducibility_data(
    crr = crr_base,
    df = ucb_float,
    vars = vars_3way,
    freq_col = "Freq",
    factor_levels_order = flo_ucb
  )
  expect_true(any(grepl("有限非負整数", err_float)))

  # 5. factor_levels_order 水準不整合
  flo_mismatch <- flo_ucb
  flo_mismatch$Dept <- c("A", "B", "C", "D", "E") # Fが欠損
  err_flo <- validate_conditional_rank_reproducibility_data(
    crr = crr_base,
    df = ucb_df,
    vars = vars_3way,
    freq_col = "Freq",
    factor_levels_order = flo_mismatch
  )
  expect_true(any(grepl("完全一致しません", err_flo)))

  # 6. 二段階検証: K > eligible_cell_count の実行エラー
  fits <- fit_all_poisson_models(ucb_df, vars_3way, "Freq")
  multi_diag <- compute_multi_baseline_diagnostics(ucb_df, vars_3way, "Freq", fits, "M5", large_n_threshold = 2000)

  crr_k_over <- crr_base
  crr_k_over$top_k <- 14L # eligible is 13

  expect_error(
    compute_conditional_rank_reproducibility(
      df = ucb_df,
      vars = vars_3way,
      freq_col = "Freq",
      factor_levels_order = flo_ucb,
      crr_config = crr_k_over,
      baseline_diagnostics = multi_diag$M5$cell_table
    ),
    "top_k \\(14\\) が適格セル数 \\(13\\) を超過しています"
  )

  # 7. F-CRR-003: quality_gate_minimum_valid_rate の事前バリデーション拒否テスト (0 < x <= 1.0)
  base_cfg_obj <- list(
    input = ucb_path,
    vars = vars_3way,
    freq = "Freq",
    output_dir = tempdir(),
    run_id = "test_qg_validation",
    factor_levels_order = flo_ucb,
    conditional_rank_reproducibility = crr_base
  )

  # (a) 値 0.0 (拒否)
  cfg_a <- base_cfg_obj
  cfg_a$conditional_rank_reproducibility$quality_gate_minimum_valid_rate <- 0.0
  expect_error(validate_analysis_config(cfg_a), "0 < x <= 1.0 の実数である必要があります")

  # (b) 負値 -0.1 (拒否)
  cfg_b <- base_cfg_obj
  cfg_b$conditional_rank_reproducibility$quality_gate_minimum_valid_rate <- -0.1
  expect_error(validate_analysis_config(cfg_b), "0 < x <= 1.0 の実数である必要があります")

  # (c) 1超 1.05 (拒否)
  cfg_c <- base_cfg_obj
  cfg_c$conditional_rank_reproducibility$quality_gate_minimum_valid_rate <- 1.05
  expect_error(validate_analysis_config(cfg_c), "0 < x <= 1.0 の実数である必要があります")

  # (d) 非数値 "invalid" (拒否)
  cfg_d <- base_cfg_obj
  cfg_d$conditional_rank_reproducibility$quality_gate_minimum_valid_rate <- "invalid"
  expect_error(validate_analysis_config(cfg_d), "0 < x <= 1.0 の実数である必要があります")

  # (e) 有効値 0.90 (通過)
  cfg_e <- base_cfg_obj
  cfg_e$conditional_rank_reproducibility$quality_gate_minimum_valid_rate <- 0.90
  expect_silent(validate_analysis_config(cfg_e))
})

# -----------------------------------------------------------------------------
# TC-04: 運用品質ゲート（有効反復率と設定可能閾値による動的制御）(F-CRR-003)
# -----------------------------------------------------------------------------
test_that("TC-04: 固定疎 fixture による運用品質ゲート発動と閾値制御", {
  sparse_path <- file.path(getwd(), "tests/fixtures/sparse_rank_gate_test.csv")
  sparse_df <- read.csv(sparse_path, stringsAsFactors = FALSE)
  sparse_vars <- c("Layer", "Group", "Outcome")
  sparse_flo <- list(
    Layer = c("L1", "L2"),
    Group = c("G1", "G2"),
    Outcome = c("O1", "O2")
  )

  sparse_fits <- fit_all_poisson_models(sparse_df, sparse_vars, "Freq")
  sparse_diag <- compute_multi_baseline_diagnostics(sparse_df, sparse_vars, "Freq", sparse_fits, "M5", large_n_threshold = 2000)

  # (1) 完全疎 fixture (sparse_rank_gate_test.csv): valid_rate = 0.0 < 0.95 のため HOLD
  crr_sparse <- list(
    enabled = TRUE,
    target_baseline_model = "M5",
    target_metric = "abs_log_oe",
    top_k = 1L,
    iterations = 500L,
    seed = 20260912L
  )

  res_sparse <- compute_conditional_rank_reproducibility(
    df = sparse_df,
    vars = sparse_vars,
    freq_col = "Freq",
    factor_levels_order = sparse_flo,
    crr_config = crr_sparse,
    baseline_diagnostics = sparse_diag$M5$cell_table
  )

  expect_identical(res_sparse$status, "INSUFFICIENT_VALID_REPLICATES")
  expect_false(res_sparse$quality_gate$passed)
  expect_equal(res_sparse$quality_gate$threshold, 0.95)
  expect_equal(res_sparse$quality_gate$valid_rate, 0.0)
  expect_equal(res_sparse$quality_gate$invalid_breakdown$rank_deficient, 500L)
  expect_null(res_sparse$cells)
  expect_true(grepl("有効反復率 .* 未満のため", res_sparse$hold_reason))

  # (2) 中程度の疎性 fixture: 有効反復率が約 85% となるデータセット
  # 既定 0.95 だと HOLD、カスタム 0.80 だと COMPUTED に切り替わることを検証
  partial_df <- data.frame(
    A = rep(c("A1", "A2"), each = 4),
    B = rep(rep(c("B1", "B2"), each = 2), 2),
    C = rep(c("C1", "C2"), 4),
    Freq = c(1, 1, 20, 20, 20, 20, 20, 20)
  )
  partial_flo <- list(A = c("A1", "A2"), B = c("B1", "B2"), C = c("C1", "C2"))
  partial_fits <- fit_all_poisson_models(partial_df, c("A", "B", "C"), "Freq")
  partial_diag <- compute_multi_baseline_diagnostics(partial_df, c("A", "B", "C"), "Freq", partial_fits, "M5", large_n_threshold = 100)

  # (2a) 未指定 / 0.95: 有効反復率 (約86%) < 0.95 のため HOLD
  crr_partial_def <- list(
    enabled = TRUE,
    target_baseline_model = "M5",
    target_metric = "abs_log_oe",
    top_k = 2L,
    iterations = 500L,
    seed = 42L
  )
  res_p_def <- compute_conditional_rank_reproducibility(
    df = partial_df,
    vars = c("A", "B", "C"),
    freq_col = "Freq",
    factor_levels_order = partial_flo,
    crr_config = crr_partial_def,
    baseline_diagnostics = partial_diag$M5$cell_table
  )
  expect_identical(res_p_def$status, "INSUFFICIENT_VALID_REPLICATES")
  expect_false(res_p_def$quality_gate$passed)
  expect_equal(res_p_def$quality_gate$threshold, 0.95)
  expect_true(res_p_def$quality_gate$valid_rate > 0.80 && res_p_def$quality_gate$valid_rate < 0.95)

  # (2b) カスタム閾値 0.80 を設定: 有効反復率 (約86%) >= 0.80 のため COMPUTED で通過
  crr_partial_custom <- crr_partial_def
  crr_partial_custom$quality_gate_minimum_valid_rate <- 0.80

  res_p_cust <- compute_conditional_rank_reproducibility(
    df = partial_df,
    vars = c("A", "B", "C"),
    freq_col = "Freq",
    factor_levels_order = partial_flo,
    crr_config = crr_partial_custom,
    baseline_diagnostics = partial_diag$M5$cell_table
  )
  expect_identical(res_p_cust$status, "COMPUTED")
  expect_true(res_p_cust$quality_gate$passed)
  expect_equal(res_p_cust$quality_gate$threshold, 0.80)
  expect_true(length(res_p_cust$cells) > 0L)
})

# -----------------------------------------------------------------------------
# TC-05: 入力行順不変性と RFC 3986 構造化正準セルID・衝突回避・可逆性 (F-CRR-004)
# -----------------------------------------------------------------------------
test_that("TC-05: 入力行シャッフル不変性と RFC 3986 準拠 cell_id の一意性・衝突不能性・可逆性", {
  fits <- fit_all_poisson_models(ucb_df, vars_3way, "Freq")
  multi_diag <- compute_multi_baseline_diagnostics(ucb_df, vars_3way, "Freq", fits, "M5", large_n_threshold = 2000)

  crr_cfg <- list(
    enabled = TRUE,
    target_baseline_model = "M5",
    target_metric = "abs_log_oe",
    top_k = 5L,
    iterations = 200L,
    seed = 20260912L
  )

  res_orig <- compute_conditional_rank_reproducibility(
    df = ucb_df,
    vars = vars_3way,
    freq_col = "Freq",
    factor_levels_order = flo_ucb,
    crr_config = crr_cfg,
    baseline_diagnostics = multi_diag$M5$cell_table
  )

  # 行順をランダムにシャッフル
  set.seed(42)
  shuffled_idx <- sample(nrow(ucb_df))
  ucb_shuffled <- ucb_df[shuffled_idx, ]
  diag_shuffled <- multi_diag$M5$cell_table[shuffled_idx, ]

  res_shuffled <- compute_conditional_rank_reproducibility(
    df = ucb_shuffled,
    vars = vars_3way,
    freq_col = "Freq",
    factor_levels_order = flo_ucb,
    crr_config = crr_cfg,
    baseline_diagnostics = diag_shuffled
  )

  expect_equal(res_orig, res_shuffled)

  # cell_id の構造確認 (RFC 3986 準拠)
  for (cell in res_orig$cells) {
    expect_match(cell$cell_id, "^Dept=[A-F]/Gender=(Male|Female)/Admit=(Admitted|Rejected)$")
  }

  # 特殊文字（=, /, ,, %, 空白）を含む因子水準での衝突不能性と可逆性の検証 (F-CRR-004)
  special_vars <- c("FactorA", "FactorB", "FactorC")
  special_flo <- list(
    FactorA = c("D=1", "D"),
    FactorB = c("G/2", "1/G=2"),
    FactorC = c("A,1", "B 2")
  )

  # 完全格子の作成 (2 * 2 * 2 = 8 セル)
  special_df <- expand.grid(
    FactorA = special_flo$FactorA,
    FactorB = special_flo$FactorB,
    FactorC = special_flo$FactorC,
    stringsAsFactors = FALSE
  )
  special_df$Freq <- rep(50L, nrow(special_df))

  special_fits <- fit_all_poisson_models(special_df, special_vars, "Freq")
  special_diag <- compute_multi_baseline_diagnostics(special_df, special_vars, "Freq", special_fits, "M1", large_n_threshold = 100)

  crr_special <- list(
    enabled = TRUE,
    target_baseline_model = "M1",
    target_metric = "abs_log_oe",
    top_k = 2L,
    iterations = 50L,
    seed = 20260912L
  )

  res_special <- compute_conditional_rank_reproducibility(
    df = special_df,
    vars = special_vars,
    freq_col = "Freq",
    factor_levels_order = special_flo,
    crr_config = crr_special,
    baseline_diagnostics = special_diag$M1$cell_table
  )

  all_ids <- vapply(res_special$cells, function(x) x$cell_id, character(1L))
  # 全 cell_id が完全一意
  expect_equal(length(all_ids), length(unique(all_ids)))

  # 具体的衝突ペアの検証:
  # ペア1: FactorA="D=1", FactorB="G/2" -> 期待: FactorA=D%3D1/FactorB=G%2F2/...
  # ペア2: FactorA="D", FactorB="1/G=2" -> 期待: FactorA=D/FactorB=1%2FG%3D2/...
  id_pair1 <- all_ids[grepl("FactorA=D%3D1/FactorB=G%2F2", all_ids)]
  id_pair2 <- all_ids[grepl("FactorA=D/FactorB=1%2FG%3D2", all_ids)]
  expect_true(length(id_pair1) > 0L)
  expect_true(length(id_pair2) > 0L)
  expect_true(all(id_pair1 != id_pair2))

  # 可逆性の検証: cell_id を / 分割 -> 最初の = 分割 -> URLdecode で元水準値が完全復元されること
  for (cell in res_special$cells) {
    tokens <- strsplit(cell$cell_id, "/", fixed = TRUE)[[1L]]
    expect_equal(length(tokens), 3L)
    for (t_idx in seq_along(tokens)) {
      eq_pos <- regexpr("=", tokens[t_idx], fixed = TRUE)
      expect_true(eq_pos > 1)
      raw_k <- utils::URLdecode(substr(tokens[t_idx], 1, eq_pos - 1))
      raw_v <- utils::URLdecode(substr(tokens[t_idx], eq_pos + 1, nchar(tokens[t_idx])))
      expect_equal(raw_k, special_vars[t_idx])
      expect_equal(raw_v, cell$factors[[special_vars[t_idx]]])
    }
  }
})

# -----------------------------------------------------------------------------
# TC-06: 未指定時の後方互換性と再現性 (F-CRR-005)
# ゴールデン（2026-09-12 生成）は主事前 α=1.0・JSON小数4桁の旧成果物。現行は主事前 α=0.5
# （Jeffreys）・丸めなしで、α=1.0 は感度分析に残る。条件付き割合以外はゴールデンの表示桁で
# 一致し、条件付き割合は旧・新とも対応する厳密な Beta 事後と合うことを確かめる。
# -----------------------------------------------------------------------------
test_that("TC-06: conditional_rank_reproducibility 未指定時の後方互換性と再現性", {
  # 出力rootはSkillのnamespace内に限られる
  temp_dir <- file.path(getwd(), "evidence_runs", "vcd_bayesian", basename(tempfile("crr_test_")))
  dir.create(temp_dir, recursive = TRUE)
  on.exit(unlink(temp_dir, recursive = TRUE), add = TRUE)

  fixture_dir <- file.path(getwd(), "tests/fixtures/dashboard_ui/ucb_admissions_three_way_v1")
  golden_path <- file.path(fixture_dir, "evidence_results.json")
  golden <- fromJSON(golden_path, simplifyVector = FALSE)

  run_once <- function(label) {
    out_dir <- file.path(temp_dir, label)
    dir.create(out_dir)
    cfg <- fromJSON(file.path(fixture_dir, "analysis_config.json"), simplifyVector = FALSE)
    cfg$output_dir <- out_dir
    cfg_file <- file.path(temp_dir, paste0(label, ".json"))
    write_json(cfg, cfg_file, auto_unbox = TRUE)
    out <- system2(
      "Rscript", c(shQuote(file.path(script_dir, "analysis.R")), "--config", shQuote(cfg_file)),
      env = paste0("ANALYSIS_EXEC_TIMESTAMP=", golden$provenance$executed_at),
      stdout = TRUE, stderr = TRUE
    )
    expect_null(attr(out, "status"), info = paste(out, collapse = "\n"))
    runs <- list.dirs(out_dir, full.names = TRUE, recursive = FALSE)
    runs <- runs[grepl("^run_", basename(runs))]
    expect_length(runs, 1L)
    file.path(runs[1L], "evidence_results.json")
  }
  file1 <- run_once("output1")
  file2 <- run_once("output2")

  # 同じ設定・同じ時刻なら、出力先が違っても結果JSONはバイト単位で一致する
  expect_identical(sha256_file(file1), sha256_file(file2))

  current <- fromJSON(file1, simplifyVector = FALSE)
  expect_false("conditional_rank_reproducibility" %in% names(current))
  expect_setequal(names(current), names(golden))

  # モデル比較・効果量・セル診断は、ゴールデンの保存桁（小数4桁）で一致する
  for (section in c("input_summary", "models", "effects", "cells")) {
    now <- unlist(current[[section]])
    old <- unlist(golden[[section]])
    expect_identical(names(now), names(old), info = section)
    now_num <- suppressWarnings(as.numeric(now))
    old_num <- suppressWarnings(as.numeric(old))
    is_num <- !is.na(old_num)
    expect_identical(is_num, !is.na(now_num), info = section)
    expect_identical(unname(now[!is_num]), unname(old[!is_num]), info = section)
    expect_lte(max(abs(now_num[is_num] - old_num[is_num])), 5.001e-5)
  }

  # 条件付き割合: 事後平均が Beta(x + α, n - x + α) の平均とモンテカルロ誤差内で合う
  view <- current$conditional_rate_view
  expect_equal(view$prior_specification$alpha, 0.5)
  expect_equal(view$sensitivity_prior$alpha, 1)
  z_from_exact <- function(rates, alpha) {
    vapply(rates, function(r) {
      a <- r$obs_numerator + alpha
      b <- r$obs_denominator - r$obs_numerator + alpha
      mcse <- sqrt(a * b / ((a + b)^2 * (a + b + 1)) / view$config_echo$n_draws)
      # ゴールデンは小数4桁なので丸め幅も許す
      max(0, abs(r$post_mean - a / (a + b)) - 5e-5) / mcse
    }, numeric(1L))
  }
  expect_identical(names(view$rates), names(golden$conditional_rate_view$rates))
  expect_true(all(z_from_exact(view$rates, 0.5) < 5))
  expect_true(all(z_from_exact(view$sensitivity_analysis$rates, 1) < 5))
  expect_true(all(z_from_exact(golden$conditional_rate_view$rates, 1) < 5))
  # 事前分布の取り違えを見分けられること
  expect_true(any(z_from_exact(view$rates, 1) > 5))
})
