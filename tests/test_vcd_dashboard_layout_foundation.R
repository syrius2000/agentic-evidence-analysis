# 3次元ダッシュボードの本文が、共有テーマの中央寄せコンテナに収まることを検証する
# （コンテナのCSSは dashboard.Rmd から .agents/shared/dashboard_theme.css へ移った）

suppressPackageStartupMessages({
  library(testthat)
})

root <- normalizePath(getwd(), mustWork = TRUE)
if (!file.exists(file.path(root, ".agents")) && identical(basename(root), "tests")) root <- dirname(root)
read_text <- function(...) paste(readLines(file.path(root, ...), encoding = "UTF-8", warn = FALSE), collapse = "\n")

css <- read_text(".agents/shared/dashboard_theme.css")
rmd <- read_text(".agents/skills/vcd-bayesian-evidence-analysis/templates/dashboard.Rmd")

test_that("共有テーマが本文コンテナの最大幅と中央寄せを定める", {
  rules <- regmatches(css, gregexpr("[^{}]*\\.dashboard-main-content[^{}]*\\{[^}]*\\}", css))[[1L]]
  expect_true(length(rules) > 0L)
  expect_true(any(grepl("max-width:\\s*[0-9]+px", rules)))
  expect_true(any(grepl("margin:\\s*(0\\s+)?auto", rules)))
})

test_that("dashboard.Rmd は共有テーマを読み、本文コンテナを使う", {
  expect_true(grepl("load_shared_dashboard_theme_css(repo_root)", rmd, fixed = TRUE))
  expect_true(grepl('<div class="dashboard-main-content">', rmd, fixed = TRUE))
})
