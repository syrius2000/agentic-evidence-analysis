#!/usr/bin/env Rscript
# tests/test_questionnaire_dashboard_real_output.R
# batch_runner.R の実際の出力から dashboard.Rmd を描画し、カードの数字が summary.csv と一致し、
# 残差プロットの画像が HTML に埋め込まれることを検証する。
# 実行: Rscript tests/test_questionnaire_dashboard_real_output.R

ca <- commandArgs(trailingOnly = FALSE)
fa <- ca[grep("^--file=", ca)]
root <- if (length(fa) > 0) {
  dirname(dirname(normalizePath(sub("^--file=", "", fa[1]))))
} else {
  normalizePath(getwd(), winslash = "/", mustWork = TRUE)
}
setwd(root)

source(file.path(root, ".agents", "shared", "dependency_check.R"))
check_r_dependencies(
  c("optparse", "jsonlite", "ggplot2", "digest", "knitr", "rmarkdown"),
  context = "テスト: test_questionnaire_dashboard_real_output.R"
)

skill_dir <- file.path(root, ".agents", "skills", "questionnaire-batch-analysis", "templates")
pass <- 0L
fail <- 0L
check <- function(label, expr) {
  ok <- tryCatch(isTRUE(expr), error = function(e) FALSE)
  cat(if (ok) "[PASS]" else "[FAIL]", label, "\n")
  if (ok) pass <<- pass + 1L else fail <<- fail + 1L
}

# HTML のカードを「ラベル → 値」で取り出す
read_cards <- function(html) {
  m <- regmatches(html, gregexpr(
    '<div class="value"[^>]*>[^<]*</div>\\s*<div class="label">[^<]*</div>', html, perl = TRUE
  ))[[1L]]
  strip <- function(x) trimws(gsub("\\s+", " ", x))
  value <- strip(sub('(?s)^<div class="value"[^>]*>([^<]*)</div>.*$', "\\1", m, perl = TRUE))
  label <- strip(sub('(?s)^.*<div class="label">([^<]*)</div>$', "\\1", m, perl = TRUE))
  setNames(gsub("&lt;", "<", value, fixed = TRUE), label)
}
card <- function(cards, pattern) {
  hit <- unname(cards[grepl(pattern, names(cards))])
  if (length(hit) == 1L) hit else NA_character_
}
embedded_png <- function(html) {
  m <- regmatches(html, regexpr('<img src="data:image/png;base64,[^"]+"\\s+alt="residual plot"', html, perl = TRUE))
  if (length(m) != 1L) return(NULL)
  jsonlite::base64_dec(sub('^<img src="data:image/png;base64,([^"]+)".*$', "\\1", m))
}
read_bytes <- function(path) readBin(path, "raw", n = file.size(path))

render_dashboard <- function(run_dir, out_file) {
  messages <- character(0)
  keep <- function(cond, restart) {
    messages <<- c(messages, conditionMessage(cond))
    invokeRestart(restart)
  }
  withCallingHandlers(
    rmarkdown::render(
      input = file.path(skill_dir, "dashboard.Rmd"),
      output_file = out_file,
      params = list(output_dir = run_dir),
      envir = new.env(parent = globalenv()),
      quiet = TRUE
    ),
    warning = function(w) keep(w, "muffleWarning"),
    message = function(m) keep(m, "muffleMessage")
  )
  list(
    html = paste(readLines(out_file, warn = FALSE, encoding = "UTF-8"), collapse = "\n"),
    messages = messages
  )
}

run_test <- function() {
  work <- tempfile("q_dash_")
  dir.create(work)
  # 既存の成果物に触れないよう、このテスト専用の出力rootを使う
  out_root <- tempfile("test_dashboard_", tmpdir = file.path(root, "evidence_runs", "questionnaire"))
  on.exit(unlink(c(work, out_root), recursive = TRUE), add = TRUE)

  ucb <- as.data.frame(datasets::UCBAdmissions)
  data_path <- file.path(work, "ucb.csv")
  config_path <- file.path(work, "questions.csv")
  utils::write.csv(ucb[rep(seq_len(nrow(ucb)), ucb$Freq), 1:3], data_path, row.names = FALSE)
  # 先頭ゼロの設問IDを含める（数値として読むと行を取り違える）
  writeLines(c(
    "survey_id,question_id,analysis_type,var1,var2,var3,output_slug,question_label,subset_expr,na_policy,ordered_levels,reference_note",
    "ucb,001,nominal_2way,Admit,Gender,,all_depts,Admit x Gender,,drop,,",
    "ucb,1,nominal_2way,Admit,Gender,,dept_c,Admit x Gender (C),Dept == 'C',drop,,",
    "ucb,003,nominal_3way,Admit,Gender,Dept,by_dept,Admit x Gender x Dept,,drop,,"
  ), config_path)

  status <- system2("Rscript", c(
    "--vanilla", shQuote(file.path(skill_dir, "batch_runner.R")),
    "--data", shQuote(data_path), "--question-config", shQuote(config_path),
    "--out", shQuote(out_root), "--run-id", "dash"
  ))
  check("batch_runner.R が正常終了する", identical(as.integer(status), 0L))
  run_dir <- file.path(out_root, "run_dash")
  s <- utils::read.csv(file.path(run_dir, "summary.csv"), stringsAsFactors = FALSE)
  slugs <- c("all_depts", "dept_c", "by_dept")
  check("summary.csv に3設問ある", nrow(s) == 3L)
  check("p値の小さい設問と大きい設問を含む", any(s$p_value < 0.001) && any(s$p_value > 0.05))

  for (i in seq_along(slugs)) {
    slug <- slugs[i]
    # ダッシュボードは更新時刻が最も新しい設問を1つ表示する。対象の設問だけを新しくする。
    jsons <- file.path(run_dir, slugs, "questionnaire_results.json")
    Sys.setFileTime(jsons, Sys.time() - 3600)
    Sys.setFileTime(jsons[i], Sys.time())

    r <- render_dashboard(run_dir, file.path(work, paste0(slug, ".html")))
    cards <- read_cards(r$html)
    expected_p <- if (s$p_value[i] < 0.001) "< 0.001" else sprintf("%.4f", s$p_value[i])
    check(paste(slug, ": カードが4枚ある"), length(cards) == 4L)
    check(paste(slug, ": 有効回答数が summary.csv と一致"), card(cards, "^有効回答数$") == as.character(s$n_used[i]))
    check(paste(slug, ": 最大残差が summary.csv と一致"), card(cards, "^最大残差") == sprintf("%.2f", s$max_abs_pearson_res[i]))
    check(paste(slug, ": p値が summary.csv と一致"), card(cards, "^P値$") == expected_p)
    check(paste(slug, ": Cramér's V が summary.csv と一致"), card(cards, "効果量") == sprintf("%.4f", s$cramer_v_marginal[i]))
    check(
      paste(slug, ": 設問の残差プロットが埋め込まれている"),
      identical(embedded_png(r$html), read_bytes(file.path(run_dir, slug, "figures", "residual_plot.png")))
    )
    check(paste(slug, ": 警告なく描画できる"), length(r$messages) == 0L)
  }

  # summary.csv に統計量の列がなく、画像もない run でも、誤った値や空白を出さない
  old_run <- file.path(work, "old_run")
  dir.create(file.path(old_run, "dept_c"), recursive = TRUE)
  file.copy(file.path(run_dir, "dept_c", "questionnaire_results.json"), file.path(old_run, "dept_c"))
  writeLines(c("question_id,status", "1,success"), file.path(old_run, "summary.csv"))
  r <- render_dashboard(old_run, file.path(work, "old_run.html"))
  cards <- read_cards(r$html)
  check("列なし: p値は JSON から読む", card(cards, "^P値$") == sprintf("%.4f", s$p_value[2L]))
  check("列なし: 最大残差は JSON から読む", card(cards, "^最大残差") == sprintf("%.2f", s$max_abs_pearson_res[2L]))
  check("列なし: Cramér's V は N/A", card(cards, "効果量") == "N/A")
  check("画像なし: 見つからないことを表示する", grepl("residual_plot.png）が見つかりません", r$html, fixed = TRUE))

  cat(sprintf("\nResults: %d passed, %d failed\n", pass, fail))
}

run_test()
if (fail > 0L) quit(status = 1L) else quit(status = 0L)
