# 3次元分析: 無効な度数や分析変数の欠測を黙って除かず、理由とCSVの行番号を示して、出力を作る前に止めること
# 契約: openspec/specs/three-way-model-assessment/spec.md「入力または設定が無効である」「ゼロセルと欠測の区別」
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

validation_env <- new.env()
sys.source(".agents/skills/vcd-bayesian-evidence-analysis/templates/config_validation.R", envir = validation_env)
find_invalid <- validation_env$find_invalid_counts
find_missing <- validation_env$find_missing_levels

test_that("有効な度数では何も返さない", {
  expect_length(find_invalid(c(3L, 0L, 5L)), 0L)
  expect_length(find_invalid(c(3, 0, 5)), 0L)
  expect_length(find_invalid(c("3", " 0", "5")), 0L)
})

test_that("無効な値を理由ごとに分け、行番号と値を示す", {
  expect_identical(
    find_invalid(c("4", "", "NA", "-2", "1.5", "Inf", "1,234")),
    c(
      "欠測（空欄またはNA）: 3行目、4行目", "数値として読めない値: 8行目（1,234）",
      "無限大: 7行目（Inf）", "負の値: 5行目（-2）", "小数: 6行目（1.5）"
    )
  )
  expect_identical(find_invalid(c(NA, NA)), "欠測（空欄またはNA）: 2行目、3行目")
  expect_identical(find_invalid(c(TRUE, NA)), c("欠測（空欄またはNA）: 3行目", "数値として読めない値: 2行目（TRUE）"))
  expect_identical(find_invalid(c(0, 0)), "総度数が0です。")
  expect_identical(find_invalid(numeric()), "総度数が0です。")
  expect_match(find_invalid(rep(-1, 12)), "11行目（-1） ほか2行$")
})

test_that("分析変数の欠測を変数ごとに示し、使わない列は見ない", {
  table <- data.frame(A = c("x", NA, "y", " "), B = c(1, 2, NA, 4), unused = NA)
  expect_identical(find_missing(table, c("A", "B")), c("A: 3行目、5行目", "B: 4行目"))
  expect_length(find_missing(table[1L, ], c("A", "B")), 0L)
})

out_root <- vcd_bayesian_test_out(root, "invalid_counts_")
tryCatch({
  vars <- c("Dept", "Gender", "Admit")
  cells <- expand.grid(Dept = c("A", "B"), Gender = c("M", "F"), Admit = c("Y", "N"))
  counts <- c("10", "20", "30", "40", "15", "25", "35", "45")
  write_table <- function(id, freq, blank_after = NULL, gender = cells$Gender) {
    lines <- c("Dept,Gender,Admit,Freq", paste(cells$Dept, gender, cells$Admit, freq, sep = ","))
    if (!is.null(blank_after)) lines <- append(lines, "", blank_after)
    path <- file.path(out_root, paste0(id, ".csv"))
    writeLines(lines, path)
    path
  }
  # 設定ファイル、その検証のみ、CLI引数の3通りで実行する
  run_modes <- function(id, input) {
    config <- file.path(out_root, paste0(id, ".json"))
    write_json(list(input = input, vars = vars, freq = "Freq", output_dir = out_root, run_id = id), config, auto_unbox = TRUE)
    list(
      validate = run_vcd_bayesian_cli(root, c("--config", config, "--validate-only")),
      config = run_vcd_bayesian_cli(root, c("--config", config)),
      cli = run_vcd_bayesian_cli(root, c(
        "--input", input, "--vars", paste(vars, collapse = ","), "--output_dir", out_root, "--run-id", paste0(id, "_c")
      ))
    )
  }
  run_dirs <- function() grep("^run_", list.files(out_root), value = TRUE)

  invalid <- list(
    missing = list(value = "", message = "欠測（空欄またはNA）: 3行目"),
    negative = list(value = "-5", message = "負の値: 3行目（-5）"),
    decimal = list(value = "2.5", message = "小数: 3行目（2.5）"),
    infinite = list(value = "Inf", message = "無限大: 3行目（Inf）"),
    text = list(value = "\"1,234\"", message = "数値として読めない値: 3行目（1,234）")
  )
  for (id in names(invalid)) {
    test_that(paste("出力を作らずに止まる:", id), {
      case <- invalid[[id]]
      for (res in run_modes(id, write_table(id, replace(counts, 2L, case$value)))) {
        expect_false(res$status == 0L)
        expect_match(res$text, "度数列 'Freq' に無効な値がある", fixed = TRUE)
        expect_match(res$text, case$message, fixed = TRUE)
        expect_false(grepl("VALID:", res$text, fixed = TRUE))
      }
      expect_length(run_dirs(), 0L)
    })
  }

  test_that("総度数が0なら止まる", {
    for (res in run_modes("zero_total", write_table("zero_total", "0"))) {
      expect_false(res$status == 0L)
      expect_match(res$text, "総度数が0です。", fixed = TRUE)
    }
    expect_length(run_dirs(), 0L)
  })

  for (case in list(list(id = "level_na", value = "NA"), list(id = "level_blank", value = ""), list(id = "level_space", value = "\"  \""))) {
    test_that(paste("分析変数の欠測でも、出力を作らずに止まる:", case$id), {
      gender <- replace(as.character(cells$Gender), c(2L, 5L), case$value)
      for (res in run_modes(case$id, write_table(case$id, counts, gender = gender))) {
        expect_false(res$status == 0L)
        expect_match(res$text, "分析変数に欠測（空欄またはNA）がある", fixed = TRUE)
        expect_match(res$text, "- Gender: 3行目、6行目", fixed = TRUE)
        expect_match(res$text, "「不明」などの別の名前", fixed = TRUE)
        expect_false(grepl("VALID:", res$text, fixed = TRUE))
      }
      expect_length(run_dirs(), 0L)
    })
  }

  test_that("度数と分析変数の問題を1回で示し、長くても途中で切れない", {
    many <- data.frame(
      Dept = NA, Gender = "", Admit = NA,
      Freq = rep(c("", "abcdefghij", "Inf", "-1000000", "2.55555"), each = 12L)
    )
    input <- file.path(out_root, "many.csv")
    write.csv(many, input, row.names = FALSE)
    res <- run_vcd_bayesian_cli(root, c("--input", input, "--vars", "Dept,Gender,Admit", "--output_dir", out_root))
    for (text in c("小数: 50行目", "- Dept: 2行目", "- Admit: 2行目", "行番号は見出しを1行目として数えています。")) {
      expect_match(res$text, text, fixed = TRUE)
    }
    expect_false(grepl("truncated", res$text, fixed = TRUE))
  })

  test_that("空行があっても、実際のファイルの行番号を示す", {
    input <- write_table("blank_line", replace(counts, 2L, "-5"), blank_after = 2L)
    res <- run_vcd_bayesian_cli(root, c("--input", input, "--vars", "Dept,Gender,Admit", "--output_dir", out_root))
    expect_match(res$text, "負の値: 4行目（-5）", fixed = TRUE)
  })

  valid <- write_table("valid", replace(counts, 2L, "0"))
  test_that("CLIで指定した列がなければ止まる", {
    for (args in list(c("--vars", "Dept,Gender,Nope"), c("--vars", "Dept,Gender,Admit", "--freq", "Nope"))) {
      res <- run_vcd_bayesian_cli(root, c("--input", valid, args, "--output_dir", out_root))
      expect_false(res$status == 0L)
      expect_match(res$text, "指定した列が入力CSVにありません: Nope", fixed = TRUE)
    }
    expect_length(run_dirs(), 0L)
  })

  test_that("度数0は有効なセルとして残り、検証のみの実行は出力を作らない", {
    res <- run_modes("valid", valid)
    expect_equal(vapply(res, `[[`, integer(1L), "status"), c(validate = 0L, config = 0L, cli = 0L))
    expect_match(res$validate$text, "VALID:", fixed = TRUE)
    expect_setequal(run_dirs(), c("run_valid", "run_valid_c"))
    result <- fromJSON(file.path(out_root, "run_valid", "evidence_results.json"))
    expect_equal(result$input_summary$n_cells, 8L)
    expect_equal(result$input_summary$total_n, 200L)
  })

  test_that("使わない列の欠測では止まらない", {
    input <- file.path(out_root, "unused_missing.csv")
    write.csv(transform(cells, Freq = as.integer(counts), Note = NA, Memo = ""), input, row.names = FALSE)
    res <- run_vcd_bayesian_cli(root, c("--input", input, "--vars", "Dept,Gender,Admit", "--output_dir", out_root, "--run-id", "unused"))
    expect_equal(res$status, 0L)
  })

  test_that("個票でも分析変数の欠測で止まる", {
    individual <- cells[rep(seq_len(8L), counts), ]
    individual$Gender[3L] <- NA
    input <- file.path(out_root, "individual_na.csv")
    write.csv(individual, input, row.names = FALSE)
    res <- run_vcd_bayesian_cli(root, c("--input", input, "--vars", "Dept,Gender,Admit", "--output_dir", out_root))
    expect_false(res$status == 0L)
    expect_match(res$text, "- Gender: 4行目", fixed = TRUE)
  })

  test_that("--freq を省いた個票は、これまでどおり行を数える", {
    individual <- cells[rep(seq_len(8L), counts), ]
    input <- file.path(out_root, "individual.csv")
    write.csv(individual, input, row.names = FALSE)
    res <- run_vcd_bayesian_cli(root, c("--input", input, "--vars", "Dept,Gender,Admit", "--output_dir", out_root, "--run-id", "individual"))
    expect_equal(res$status, 0L)
    expect_equal(fromJSON(file.path(out_root, "run_individual", "evidence_results.json"))$input_summary$total_n, 220L)
  })
}, finally = unlink(out_root, recursive = TRUE))

test_that("リポジトリの例のCSVに、無効な度数や水準の欠測はない", {
  for (path in list.files("examples", pattern = "[.]csv$", full.names = TRUE)) {
    table <- read.csv(path, check.names = FALSE)
    if ("Freq" %in% names(table)) expect_length(find_invalid(table$Freq), 0L)
    expect_length(find_missing(table, names(table)), 0L)
  }
})

cat("[OK] test_three_way_invalid_counts\n")
