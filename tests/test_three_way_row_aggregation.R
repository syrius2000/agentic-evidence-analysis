# 3次元分析: 同じ水準の組合せが複数行に分かれた集計表でも、合算済みの表と同じ結果になること
# 契約: openspec/specs/three-way-model-assessment/spec.md「集計単位と前提の確定」
suppressPackageStartupMessages({
  library(testthat)
  library(jsonlite)
})
source(if (file.exists("tests/helpers/helpers_vcd_bayesian_run.R")) {
  "tests/helpers/helpers_vcd_bayesian_run.R"
} else {
  "helpers/helpers_vcd_bayesian_run.R"
})
root <- vcd_bayesian_test_root()
setwd(root)

compute_env <- new.env()
sys.source(".agents/skills/vcd-bayesian-evidence-analysis/templates/pass1_compute.R", envir = compute_env)
aggregate_cells <- compute_env$aggregate_duplicate_cells

test_that("合算の関数: 度数の合計、行順、ゼロ、欠測の水準を保つ", {
  d <- data.frame(
    A = c("y", "x", "y", "x", NA, NA), B = c("p", "p", "p", "q", "p", "p"),
    extra = 1:6, Freq = c(1, 2, 3, 0, 4, 5)
  )
  out <- aggregate_cells(d, c("A", "B"), "Freq")
  expect_identical(names(out), c("A", "B", "Freq"))
  expect_identical(out$A, c("y", "x", "x", NA))
  expect_identical(out$B, c("p", "p", "q", "p"))
  expect_identical(out$Freq, c(4, 2, 0, 9))

  # 余分な列があっても重複がなければ変更しない
  unique_rows <- d[c(1, 2, 4), ]
  expect_identical(aggregate_cells(unique_rows, c("A", "B"), "Freq"), unique_rows)

  # 水準名の連結が同じになる別々のセルを混同しない
  sep <- data.frame(A = c("a.b", "a", "a b", "a"), B = c("c", "b.c", "c", "b c"), Freq = 1:4)
  expect_identical(aggregate_cells(sep, c("A", "B"), "Freq"), sep)
})

out_root <- vcd_bayesian_test_out(root, "row_aggregation_")
tryCatch({
  vars <- c("Class", "Sex", "Survived")
  titanic <- read.csv("examples/titanic.csv", stringsAsFactors = FALSE)
  # 分析の実装と別に、Rの集計関数で合算済みの表を作る
  reference <- aggregate(Freq ~ Class + Sex + Survived, data = titanic, FUN = sum)
  first_seen <- unique(do.call(paste, c(titanic[vars], sep = "|")))
  reference <- reference[match(first_seen, do.call(paste, c(reference[vars], sep = "|"))), ]
  # 同じセルを2行に分け、行を並べ替えた表（分析に使わない列はない）
  split_rows <- rbind(
    transform(reference, Freq = floor(Freq / 3)),
    transform(reference, Freq = Freq - floor(Freq / 3))
  )
  split_rows <- split_rows[c(seq(2, 32, 2), seq(1, 31, 2)), ]

  run_table <- function(id, table = NULL, input = file.path(out_root, paste0(id, ".csv"))) {
    if (!is.null(table)) write.csv(table, input, row.names = FALSE)
    run <- run_vcd_bayesian_config(root, out_root, id, input = input, vars = vars, response_var = "Survived")
    run$meta <- fromJSON(file.path(run$run_dir, "run_meta.json"))$input_aggregation
    run
  }
  ref <- run_table("reference", reference)
  extra <- run_table("extra_column", input = "examples/titanic.csv")
  split <- run_table("split_rows", split_rows)

  sorted_cells <- function(run, base) {
    cells <- run$results$cells$by_base_model[[base]]$full_data
    cells <- cells[do.call(order, cells[vars]), ]
    rownames(cells) <- NULL
    cells
  }
  model_row <- function(run, id) {
    s <- run$results$models$summary
    s[s$model_id == id, ]
  }

  test_that("入力行数・セル数・総度数を分けて記録する", {
    expect_equal(extra$meta, list(n_input_rows = 32L, n_cells = 16L, total_n = 2201L))
    expect_equal(split$meta, list(n_input_rows = 32L, n_cells = 16L, total_n = 2201L))
    expect_equal(ref$meta, list(n_input_rows = 16L, n_cells = 16L, total_n = 2201L))
    expect_equal(extra$results$input_summary$n_cells, 16L)
    expect_equal(extra$results$input_summary$total_n, 2201L)
  })

  test_that("飽和モデルの逸脱度と自由度は0になる", {
    for (run in list(ref, extra, split)) {
      expect_lt(abs(model_row(run, "M9")$deviance), 1e-6)
      expect_equal(model_row(run, "M9")$df, 0L)
    }
  })

  test_that("相互独立モデルの逸脱度は、周辺度数から直接求めた値と一致する", {
    tab <- xtabs(Freq ~ Class + Sex + Survived, data = titanic)
    n <- sum(tab)
    expected <- outer(outer(apply(tab, 1, sum), apply(tab, 2, sum)), apply(tab, 3, sum)) / n^2
    g2 <- 2 * sum(ifelse(tab > 0, tab * log(tab / expected), 0))
    for (run in list(ref, extra, split)) {
      expect_equal(model_row(run, "M1")$deviance, g2, tolerance = 1e-6)
      expect_equal(model_row(run, "M1")$df, 10L)
    }
  })

  test_that("余分な列のある表と合算済みの表で、結果が一致する", {
    expect_equal(extra$results$models$summary, ref$results$models$summary)
    expect_equal(extra$results$effects, ref$results$effects)
    expect_equal(extra$results$cells, ref$results$cells)
    expect_equal(extra$results$posterior, ref$results$posterior)
  })

  test_that("同じ行が分かれ、順序が違っても、モデルとセルの結果が一致する", {
    expect_equal(split$results$models$summary, ref$results$models$summary, tolerance = 1e-6)
    for (base in names(ref$results$cells$by_base_model)) {
      expect_equal(sorted_cells(split, base), sorted_cells(ref, base), tolerance = 1e-6)
    }
  })

  test_that("度数ゼロのセルを残す", {
    zero <- reference
    zero$Freq[1:2] <- 0
    zero_split <- rbind(transform(zero, Freq = 0), zero)
    run <- run_table("zero_cells", zero_split)
    cells <- run$results$cells$by_base_model$M1$full_data
    expect_equal(nrow(cells), 16L)
    expect_equal(sum(cells$Freq == 0), sum(zero$Freq == 0))
    expect_equal(run$meta$total_n, sum(zero$Freq))
  })
}, finally = unlink(out_root, recursive = TRUE))

cat("[OK] test_three_way_row_aggregation\n")
