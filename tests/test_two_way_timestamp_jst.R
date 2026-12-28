# 2次元分析: 実行環境の時間帯によらず timestamp_jst が日本時間になること。文書のエラーコードが実装にあること
suppressPackageStartupMessages({
  library(testthat)
  library(jsonlite)
})
root <- normalizePath(".", winslash = "/", mustWork = TRUE)
if (!file.exists(file.path(root, ".agents")) && identical(basename(root), "tests")) root <- dirname(root)
setwd(root)
source(".agents/shared/pass0_contract.R")
source("tests/helpers/helpers_two_way_canonical_run.R")

# 記録された時刻を日本時間として読み、実行の前後に収まることを確かめる
expect_jst_between <- function(stamp, before, after) {
  expect_match(stamp, "^\\d{4}-\\d{2}-\\d{2}T\\d{2}:\\d{2}:\\d{2}\\+09:00$")
  recorded <- as.numeric(as.POSIXct(stamp, format = "%Y-%m-%dT%H:%M:%S+09:00", tz = "Asia/Tokyo"))
  expect_gte(recorded, floor(as.numeric(before)))
  expect_lte(recorded, as.numeric(after))
}

out_base <- file.path(root, "evidence_runs", "vcd_categorical", basename(tempfile("timestamp_jst_")))
dir.create(out_base, recursive = TRUE)
tryCatch({
  csv <- c("Treatment,Outcome,Freq", "Drug,Yes,50", "Drug,No,30", "Placebo,Yes,20", "Placebo,No,60")
  for (tz in c("UTC", "America/New_York", "Asia/Tokyo")) {
    id <- gsub("[^A-Za-z]", "_", tz)
    test_that(paste("成功した結果の時刻:", tz), {
      before <- Sys.time()
      res <- run_two_way_canonical(out_base, id, csv, c("Treatment", "Outcome"), env = paste0("TZ=", tz))
      after <- Sys.time()
      expect_equal(res$status, 0L)
      results <- fromJSON(file.path(res$out, res$run, "categorical_results.json"))
      expect_jst_between(results$provenance$timestamp_jst, before, after)
    })
    test_that(paste("開始前に止まったときの記録の時刻:", tz), {
      out <- file.path(out_base, paste0(id, "_failed"))
      before <- Sys.time()
      res <- run_two_way_cli(c("--out", out), env = paste0("TZ=", tz))
      after <- Sys.time()
      expect_false(res$status == 0L)
      state <- fromJSON(file.path(out, "run_state.json"))
      expect_identical(state$error_code, "MISSING_REQUIRED_CONFIG")
      expect_jst_between(state$timestamp_jst, before, after)
    })
  }
}, finally = unlink(out_base, recursive = TRUE))

test_that("workflow.md の入力検証のエラーコードは、すべて実装にある", {
  skill <- ".agents/skills/vcd-categorical-analysis"
  doc <- readLines(file.path(skill, "references/workflow.md"), encoding = "UTF-8")
  section <- doc[grep("^## 入力受入境界", doc):(grep("^## 全体フロー", doc) - 1L)]
  codes <- unique(unlist(regmatches(section, gregexpr("(?<=`)[A-Z]+(_[A-Z]+)+(?=`)", section, perl = TRUE))))
  expect_gt(length(codes), 5L)
  code_files <- c(list.files(file.path(skill, "R"), full.names = TRUE), file.path(skill, "templates/analysis.R"))
  source_text <- paste(unlist(lapply(code_files, readLines, encoding = "UTF-8")), collapse = "\n")
  for (code in codes) expect_true(grepl(paste0("\"", code, "\""), source_text, fixed = TRUE), info = code)
})

cat("[OK] test_two_way_timestamp_jst\n")
