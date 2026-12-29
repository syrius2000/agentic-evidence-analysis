#!/usr/bin/env Rscript
# tests/test_questionnaire_effect_label.R
# batch_runner.R の effect_label() が、コーエンの基準（0.1・0.3・0.5 を √df* で割る。
# 未満は negligible）に従い、vcd-categorical-analysis の report.Rmd と一致することを検証する。
# 実行: Rscript tests/test_questionnaire_effect_label.R （リポジトリルートから。パッケージ不要）

root <- normalizePath(".", mustWork = TRUE)
skills <- file.path(root, ".agents", "skills")
runner_path <- file.path(skills, "questionnaire-batch-analysis", "templates", "batch_runner.R")
report_path <- file.path(skills, "vcd-categorical-analysis", "templates", "report.Rmd")

# スクリプト全体は実行せず、指定した関数の定義だけを取り出して評価する
load_functions <- function(lines, fun_names) {
  env <- new.env(parent = baseenv())
  for (expr in as.list(parse(text = lines, keep.source = FALSE))) {
    if (is.call(expr) && identical(expr[[1L]], as.name("<-")) &&
        is.name(expr[[2L]]) && as.character(expr[[2L]]) %in% fun_names) {
      eval(expr, env)
    }
  }
  stopifnot(all(fun_names %in% ls(env)))
  env
}

# Rmd の R チャンクの中身だけを返す
rmd_code <- function(path) {
  lines <- readLines(path, encoding = "UTF-8", warn = FALSE)
  fence <- grepl("^```", lines)
  starts <- grep("^```\\{r", lines)
  unlist(lapply(starts, function(s) {
    e <- which(fence & seq_along(lines) > s)[1L]
    if (e - s > 1L) lines[(s + 1L):(e - 1L)] else character(0)
  }))
}

runner <- load_functions(readLines(runner_path, encoding = "UTF-8", warn = FALSE), "effect_label")
report <- load_functions(rmd_code(report_path), c("cramer_v_df_star", "cramer_effect_label_from_v", "cohen_reference_note"))

fail <- 0L
check <- function(label, actual, expected) {
  if (identical(actual, expected)) {
    cat("[PASS]", label, "\n")
  } else {
    cat(sprintf("[FAIL] %s: expected %s, got %s\n", label, format(expected), format(actual)))
    fail <<- fail + 1L
  }
}
label_of <- function(v, df_star) tryCatch(runner$effect_label(v, df_star), error = function(e) conditionMessage(e))

# 代表値（df* = 1）
check("V=0.05, df*=1", label_of(0.05, 1L), "negligible")
check("V=0.12, df*=1", label_of(0.12, 1L), "small")
check("V=0.35, df*=1", label_of(0.35, 1L), "medium")
check("V=0.60, df*=1", label_of(0.60, 1L), "large")

# 境界値（しきい値ちょうどは上の区分）
for (df_star in 1:5) {
  cut <- c(0.1, 0.3, 0.5) / sqrt(df_star)
  at <- c("small", "medium", "large")
  below <- c("negligible", "small", "medium")
  for (i in seq_along(cut)) {
    check(sprintf("df*=%d しきい値 %.4f ちょうど", df_star, cut[i]), label_of(cut[i], df_star), at[i])
    check(sprintf("df*=%d しきい値 %.4f の直下", df_star, cut[i]), label_of(cut[i] - 1e-9, df_star), below[i])
  }
}

# 計算できない入力は NA
check("V=NA", label_of(NA_real_, 1L), NA_character_)
check("V=NaN", label_of(NaN, 1L), NA_character_)
check("df*=NA", label_of(0.2, NA_integer_), NA_character_)
check("df*=0", label_of(0.2, 0L), NA_character_)

# report.Rmd の cramer_effect_label_from_v() との一致
grid_v <- seq(0, 1, by = 0.005)
for (r in 2:6) {
  for (k in 2:6) {
    tab <- matrix(1, nrow = r, ncol = k)
    expected <- vapply(grid_v, report$cramer_effect_label_from_v, character(1), tab2 = tab)
    actual <- vapply(grid_v, label_of, character(1), df_star = min(r - 1L, k - 1L))
    check(sprintf("report.Rmd と一致 %dx%d", r, k), actual, expected)
  }
}

# report.Rmd の参考ラベル: 注意書きは「小」以下のときだけ付ける
note <- report$cohen_reference_note
caution <- "。対象が大きい集団では、この差でも意味がありうる"
check("注意書き: negligible", note("negligible"), paste0("（参考：コーエンの基準では小に満たない", caution, "）"))
check("注意書き: small", note("small"), paste0("（参考：コーエンの基準では小", caution, "）"))
check("注意書き: medium", note("medium"), "（参考：コーエンの基準では中）")
check("注意書き: large", note("large"), "（参考：コーエンの基準では大）")
check("注意書き: NA", note(NA_character_), "")
check("注意書き: 未知のラベル", note("very_large"), "")

cat(sprintf("\n失敗: %d\n", fail))
quit(status = if (fail > 0L) 1L else 0L)
