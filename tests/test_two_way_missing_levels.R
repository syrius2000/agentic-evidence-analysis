# 2次元分析: 分析変数の欠測（空欄・NA）を黙って除いたり水準にしたりせず、列名とCSVの行番号を示して止めること
suppressPackageStartupMessages({
  library(testthat)
  library(jsonlite)
})
root <- normalizePath(".", winslash = "/", mustWork = TRUE)
if (!file.exists(file.path(root, ".agents")) && identical(basename(root), "tests")) root <- dirname(root)
setwd(root)
source(".agents/shared/pass0_contract.R")
source(".agents/skills/vcd-categorical-analysis/R/validate_input.R")

vars <- c("Treatment", "Outcome")
valid <- data.frame(
  Treatment = c("Drug", "Drug", "Placebo", "Placebo"), Outcome = c("Yes", "No", "Yes", "No"),
  Freq = c(50L, 30L, 20L, 60L), stringsAsFactors = FALSE
)
check <- function(data, freq = "Freq", input_mode = "aggregated", ...) {
  validate_input_table(data, vars = vars, freq = freq, input_mode = input_mode, ...)
}

test_that("NA・空欄・空白のどれでも止まり、変数ごとに行番号を示す", {
  for (value in c(NA, "", "  ")) {
    data <- rbind(valid, valid)
    data$Treatment[c(2L, 5L)] <- value
    data$Outcome[7L] <- value
    message <- conditionMessage(expect_error(check(data)))
    expect_match(message, "[MISSING_VARIABLE_VALUES] 分析変数に欠測（空欄またはNA）がある", fixed = TRUE)
    expect_match(message, "- Treatment: 3行目、6行目\n- Outcome: 8行目\n", fixed = TRUE)
    expect_match(message, "「不明」などの別の名前", fixed = TRUE)
  }
})

test_that("個票と因子でも止まる", {
  individual <- valid[rep(1:4, valid$Freq), vars]
  individual$Outcome[3L] <- NA
  expect_error(check(individual, NULL, "individual"), "- Outcome: 4行目", fixed = TRUE)
  individual$Outcome <- factor(individual$Outcome)
  expect_error(check(individual, NULL, "individual"), "- Outcome: 4行目", fixed = TRUE)
})

test_that("使わない列の欠測と度数0では止まらず、結果は変わらない", {
  extra <- transform(valid, Note = NA, Memo = "")
  expect_equal(check(extra), check(valid))
  zero <- transform(valid, Freq = c(50L, 0L, 20L, 60L))
  expect_equal(attr(check(zero), "n_total"), 130L)
})

test_that("既存の度数エラーは、欠測より先に同じコードで止まる", {
  data <- valid
  data$Treatment[1L] <- NA
  data$Freq[2L] <- -1L
  expect_error(check(data), "NEGATIVE_COUNT_DETECTED", fixed = TRUE)
})

out_base <- file.path(root, "evidence_runs", "vcd_categorical", basename(tempfile("missing_levels_")))
dir.create(out_base, recursive = TRUE)
tryCatch({
  # Pass 0 の来歴を付けて、確定設定から analysis.R を実行する
  run_canonical <- function(id, lines, freq = "Freq", input_mode = "aggregated") {
    input <- file.path(out_base, paste0(id, ".csv"))
    writeLines(lines, input)
    config_sha <- compute_canonical_config_sha256(
      vars = vars, freq = freq, input_mode = input_mode, prior_alpha = 0.5, practical_delta = NULL
    )
    inspection <- file.path(out_base, paste0(id, "_inspection.json"))
    write_json(list(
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
    write_json(config, config_path, auto_unbox = TRUE)
    out <- file.path(out_base, id)
    text <- suppressWarnings(system2("Rscript", shQuote(c(
      ".agents/skills/vcd-categorical-analysis/templates/analysis.R", "--config", config_path, "--out", out
    )), stdout = TRUE, stderr = TRUE))
    status <- attr(text, "status")
    list(
      status = if (is.null(status)) 0L else status, text = paste(text, collapse = "\n"),
      run = grep("^run_", list.files(out), value = TRUE), out = out
    )
  }
  csv <- c("Treatment,Outcome,Freq,Note", "Drug,Yes,50,", "", "Drug,No,30,NA", "NA,Yes,20,", "Placebo,,60,", "Placebo,Yes,20,", "Placebo,No,60,")

  test_that("analysis.R は計算結果を作らず、失敗の記録に理由と実際の行番号を残す", {
    res <- run_canonical("missing", csv)
    expect_false(res$status == 0L)
    expect_match(res$text, "- Treatment: 5行目\n- Outcome: 6行目", fixed = TRUE)
    expect_length(res$run, 1L)
    run_dir <- file.path(res$out, res$run)
    expect_identical(list.files(run_dir), "run_meta.json")
    meta <- fromJSON(file.path(run_dir, "run_meta.json"))
    expect_identical(meta$run_state, "failed")
    expect_identical(meta$error_code, "MISSING_VARIABLE_VALUES")
    expect_match(meta$failure_reason, "- Treatment: 5行目\n- Outcome: 6行目", fixed = TRUE)
    expect_match(meta$failure_reason, "行番号は見出しを1行目として数えています。$")
  })

  test_that("該当行が多くても、メッセージが途中で切れない", {
    lines <- c("Treatment,Outcome,Freq,Note", rep("Drug,Yes,1,", 100000L), rep(",,1,", 20L))
    res <- run_canonical("many", lines)
    expect_match(res$text, "- Outcome: 100002行目", fixed = TRUE)
    expect_match(res$text, "ほか10行", fixed = TRUE)
    expect_match(res$text, "行番号は見出しを1行目として数えています。", fixed = TRUE)
  })

  test_that("欠測を「不明」に置き換えれば、総度数を保って計算する", {
    named <- sub("^NA,", "不明,", sub("^Placebo,,", "Placebo,不明,", csv))
    res <- run_canonical("named", named)
    expect_equal(res$status, 0L)
    expect_match(res$text, "総度数 N = 240", fixed = TRUE)
  })
}, finally = unlink(out_base, recursive = TRUE))

cat("[OK] test_two_way_missing_levels\n")
