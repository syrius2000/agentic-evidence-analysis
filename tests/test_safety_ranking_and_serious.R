#!/usr/bin/env Rscript
# tests/test_safety_ranking_and_serious.R
# Safety の比較レポート: 差の大きい順の並び、0をまたぐ印、重篤な事象の別表（全件）

source(".agents/skills/vcd-categorical-reporting/comparative_reporting.R")

failures <- 0L
assert_true <- function(cond, msg) {
  ok <- isTRUE(cond)
  cat(sprintf("[%s] %s\n", if (ok) "PASS" else "FAIL", msg))
  if (!ok) failures <<- failures + 1L
}
test_root <- file.path(normalizePath("."), "evidence_runs/vcd_categorical_reporting", paste0("ranking_", Sys.getpid()))
run_no <- 0L
report <- function(df, ...) {
  run_no <<- run_no + 1L
  generate_comparative_report(df, reference_arm = "Placebo", output_dir = file.path(test_root, run_no), ...)
}
error_of <- function(expr) tryCatch({ force(expr); "NO_ERROR" }, error = function(e) conditionMessage(e))
read_text <- function(path) paste(readLines(path, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
# 一覧と別表の行（セルの文字列）を HTML から取り出す
table_rows <- function(html, id) {
  rows <- xml2::xml_find_all(xml2::read_html(html), sprintf("//table[@id='%s']/tbody/tr", id))
  lapply(rows, function(r) xml2::xml_text(xml2::xml_find_all(r, "./td")))
}
md_rows <- function(md, first_header) {
  lines <- strsplit(md, "\n", fixed = TRUE)[[1L]]
  start <- grep(paste0("^\\| ", first_header, " \\|"), lines)
  if (length(start) != 1L) return(list())
  body <- lines[(start + 2L):length(lines)]
  body <- body[seq_len(which(!startsWith(body, "|"))[[1L]] - 1L)]
  lapply(strsplit(body, "|", fixed = TRUE), function(x) trimws(x[-1L]))
}
first_cell <- function(rows) vapply(rows, `[[`, character(1L), 1L)

tryCatch({
  n <- 1000L
  themes <- c("a_none", "b_large", "c_down", "d_mid", "e_rare_serious")
  df <- data.frame(
    theme = rep(themes, each = 2L), arm = rep(c("Drug", "Placebo"), 5L),
    events = c(50L, 50L, 150L, 60L, 20L, 90L, 80L, 40L, 2L, 0L), total = n,
    serious = rep(c("N", "N", "N", "N", "Y"), each = 2L), stringsAsFactors = FALSE
  )
  res <- report(df, serious_col = "serious")
  html <- read_text(res$html_path)
  md <- read_text(res$md_path)
  s <- res$summary_df

  cat("=== 差の大きい順 ===\n")
  assert_true(identical(s$theme[1:2], c("b_large", "d_mid")) && identical(s$theme[[5L]], "c_down"), "増える差が上、減る差（マイナス）が最後")
  assert_true(!is.unsorted(-s$rd_estimate), "summary_df は RD の降順")
  main <- table_rows(html, "comparative-evidence-table")
  csv <- utils::read.csv(res$csv_path, stringsAsFactors = FALSE)
  assert_true(identical(first_cell(main), s$theme) && identical(first_cell(md_rows(md, "テーマ")), s$theme) && identical(csv$theme, s$theme),
    "HTML・Markdown・CSV の順が一致")
  assert_true(all(themes %in% first_cell(main)), "差が小さい事象も一覧から消えない")
  assert_true(grepl('aria-sort="descending" tabindex="0" role="columnheader">RD', html, fixed = TRUE), "RD 見出しが降順の状態で始まる")
  # 数値は並び順に影響されない: 1事象だけを計算しても同じ値になる
  solo <- report(df[df$theme == "d_mid", ])$summary_df
  same <- s[s$theme == "d_mid", ]
  rownames(same) <- NULL
  assert_true(identical(solo, same), "並べ替えで推定値と乱数シードは変わらない")
  shuffled <- report(df[rev(seq_len(nrow(df))), ], serious_col = "serious")$summary_df
  assert_true(identical(shuffled, s), "入力の行順は結果に影響しない")

  cat("=== 同順位と計算できない値 ===\n")
  pairs <- list(list(target = "A", reference = "P"), list(target = "B", reference = "P"))
  fake <- data.frame(theme = letters[1:6], target_arm = c("B", "A", "A", "A", "A", "B"), reference_arm = "P",
    rd_estimate = c(0.5, NA, 0.1, 0.3, 0.1, -0.2))
  assert_true(identical(risk_difference_order(fake, pairs), c(4L, 3L, 5L, 2L, 1L, 6L)), "比較ごとに降順、同じ差は元の順、欠測は比較の最後")
  assert_true(identical(interval_includes_zero(c(-1, 0, 0.1, -2, NA), c(1, 1, 1, -1, 1)), c(TRUE, TRUE, FALSE, FALSE, NA)), "0に接する区間も0をまたぐ扱い、区間がなければ NA")
  three <- rbind(df[, 1:4], data.frame(theme = themes, arm = "High", events = c(60L, 70L, 80L, 200L, 1L), total = n))
  multi <- report(three)
  blocks <- rle(multi$summary_df$target_arm)
  assert_true(identical(blocks$values, c("Drug", "High")) && all(tapply(-multi$summary_df$rd_estimate, multi$summary_df$target_arm, function(x) !is.unsorted(x))),
    "比較が複数なら、比較ごとにまとめて降順")
  assert_true(!grepl('aria-sort="descending" tabindex', read_text(multi$html_path), fixed = TRUE) && grepl("比較ごとに、差", read_text(multi$md_path), fixed = TRUE), "複数比較では表全体の降順と示さない")

  cat("=== 0をまたぐ印 ===\n")
  crossing <- s$rd_interval_lower <= 0 & s$rd_interval_upper >= 0
  assert_true(any(crossing) && any(!crossing), "印のある行とない行の両方がある")
  assert_true(identical(grepl("△ 0をまたぐ", vapply(main, `[[`, character(1L), 5L), fixed = TRUE), crossing), "HTML の印は0をまたぐ行だけに文字で付く")
  assert_true(identical(grepl("△", vapply(md_rows(md, "テーマ"), `[[`, character(1L), 5L), fixed = TRUE), crossing), "Markdown の印も同じ行に付く")
  for (text in c("差がないかもしれない", "同等であることの証明ではありません", "害のない薬でも", "薬の害の証明ではありません", "多重性は調整していません")) {
    assert_true(grepl(text, html, fixed = TRUE) && grepl(text, md, fixed = TRUE), paste("読み方の説明:", text))
  }

  cat("=== 重篤な事象の別表 ===\n")
  serious <- table_rows(html, "serious-events-table")
  assert_true(identical(first_cell(serious), "e_rare_serious") && identical(first_cell(md_rows(md, "事象")), "e_rare_serious"), "まれで重篤な事象が HTML と Markdown の別表に出る")
  assert_true(identical(serious[[1L]][3:4], c("2 / 1000", "0 / 1000")) && grepl("△", serious[[1L]][[5L]], fixed = TRUE), "別表に人数と0をまたぐ印が出る")
  assert_true(regexpr('id="serious-events"', html, fixed = TRUE) < regexpr('id="comparative-evidence-table"', html, fixed = TRUE), "別表は一覧より上にある")
  one_arm <- df[!(df$theme == "e_rare_serious" & df$arm == "Placebo"), ]
  dropped <- report(one_arm, serious_col = "serious")
  dropped_rows <- table_rows(read_text(dropped$html_path), "serious-events-table")
  assert_true(!"e_rare_serious" %in% dropped$summary_df$theme && identical(first_cell(dropped_rows), "e_rare_serious") &&
    identical(dropped_rows[[1L]][3:4], c("2 / 1000", "入力に行なし")) && grepl("計算できない", dropped_rows[[1L]][[5L]], fixed = TRUE),
    "片方の群の行がない重篤な事象も別表に残る")
  assert_true(grepl("一覧に出せない事象が1件あります", read_text(dropped$md_path), fixed = TRUE), "一覧に出せない事象は名前を示す")
  meta <- read_run_control(res$run_output_dir)
  assert_true(identical(meta$seriousness$source, "input_column") && identical(unlist(meta$seriousness$serious_themes), "e_rare_serious"), "重篤性の来歴を run_meta に残す")

  cat("=== 重篤性の情報がない・空欄・不正 ===\n")
  none <- report(df)
  none_html <- read_text(none$html_path)
  assert_true(grepl("重篤性の情報がありません", none_html, fixed = TRUE) && grepl("重篤な事象がないという意味ではありません", none_html, fixed = TRUE) &&
    grepl("重篤性の情報がありません", read_text(none$md_path), fixed = TRUE) && length(table_rows(none_html, "serious-events-table")) == 0L,
    "列の指定がなければ、情報がないと書き、列名から推測しない")
  assert_true(identical(none$summary_df, s) && identical(names(none$summary_df), names(solo)), "重篤性の指定は要約の数値と列を変えない")
  blank <- transform(df, serious = ifelse(theme == "a_none", NA, serious))
  assert_true(grepl("空欄の事象が1件あり、別表には入っていません。確認してください: a_none", read_text(report(blank, serious_col = "serious")$md_path), fixed = TRUE), "空欄の事象は名前を示す")
  assert_true(grepl("重篤と指定された事象はありません", read_text(report(transform(df, serious = FALSE), serious_col = "serious")$md_path), fixed = TRUE), "該当なしと情報なしを区別する")
  before <- list.files(test_root)
  assert_true(grepl("MISSING_COLUMNS", error_of(report(df, serious_col = "sae"))), "指定した列がなければ停止")
  assert_true(grepl("INVALID_SERIOUS_FLAG", error_of(report(transform(df, serious = events), serious_col = "serious"))), "度数の列など、使えない値は停止")
  assert_true(grepl("INCONSISTENT_SERIOUS_FLAG", error_of(report(transform(df, serious = arm == "Drug"), serious_col = "serious"))), "群で値が食い違えば停止")
  assert_true(grepl("INVALID_SERIOUS_COLUMN", error_of(report(df, serious_col = "serious", domain = "rwd"))), "Safety 以外での指定は停止")
  assert_true(identical(list.files(test_root), before), "停止時は出力を予約しない")

  cat("=== Safety 以外と、特殊文字 ===\n")
  rwd <- report(df, domain = "rwd")
  rwd_html <- read_text(rwd$html_path)
  assert_true(identical(rwd$summary_df$theme, themes) && !grepl("△", rwd_html, fixed = TRUE) && !grepl('id="serious-events"', rwd_html, fixed = TRUE), "Safety 以外は名前順のままで、印も別表もない")
  hostile <- transform(df, theme = ifelse(theme == "e_rare_serious", "<img src=x>|y", theme))
  hostile_res <- report(hostile, serious_col = "serious")
  assert_true(!grepl("<img src=x>", read_text(hostile_res$html_path), fixed = TRUE) && grepl("<img src=x>\\|y", read_text(hostile_res$md_path), fixed = TRUE), "別表の事象名をエスケープする")
}, finally = unlink(test_root, recursive = TRUE, force = TRUE))

if (failures > 0L) stop(sprintf("%d 件の検査に失敗しました", failures))
cat("すべて合格\n")
