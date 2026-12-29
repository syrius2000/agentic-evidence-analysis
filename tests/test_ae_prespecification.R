#!/usr/bin/env Rscript
# tests/test_ae_prespecification.R
# 有害事象の「事前の記載」: 読み込み、固定、照合、「重視する事象」の由来と表示

source(".agents/skills/vcd-categorical-reporting/comparative_reporting.R")

if (!requireNamespace("yaml", quietly = TRUE)) stop("このテストには yaml パッケージが必要です")

failures <- 0L
assert_true <- function(cond, msg) {
  ok <- isTRUE(cond)
  cat(sprintf("[%s] %s\n", if (ok) "PASS" else "FAIL", msg))
  if (!ok) failures <<- failures + 1L
}
error_of <- function(expr) tryCatch({ force(expr); "NO_ERROR" }, error = function(e) conditionMessage(e))
read_text <- function(path) paste(readLines(path, warn = FALSE, encoding = "UTF-8"), collapse = "\n")

test_root <- file.path(normalizePath("."), "evidence_runs/vcd_categorical_reporting", paste0("prespec_", Sys.getpid()))
work <- tempfile("prespec_")
dir.create(work)
run_no <- 0L
report <- function(df, ...) {
  run_no <<- run_no + 1L
  generate_comparative_report(df, reference_arm = "プラセボ", output_dir = file.path(test_root, run_no), ...)
}
html_rows <- function(res) {
  rows <- xml2::xml_find_all(xml2::read_html(read_text(res$html_path)), "//table[@id='priority-events-table']/tbody/tr")
  lapply(rows, function(r) xml2::xml_text(xml2::xml_find_all(r, "./td")))
}
md_rows <- function(res) {
  lines <- strsplit(read_text(res$md_path), "\n", fixed = TRUE)[[1L]]
  start <- grep("^\\| 由来 \\|", lines)
  if (length(start) != 1L) return(list())
  body <- lines[(start + 2L):length(lines)]
  body <- body[seq_len(which(!startsWith(body, "|"))[[1L]] - 1L)]
  lapply(strsplit(body, "|", fixed = TRUE), function(x) trimws(x[-1L]))
}
column <- function(rows, i) vapply(rows, `[[`, character(1L), i)
origin_of <- function(res, event) column(html_rows(res), 1L)[column(html_rows(res), 2L) == event]
meta_of <- function(res) read_run_control(res$run_output_dir)$prespecification

# 度数をテストごとに少し変え、前のテストの解析を「同じデータの先行解析」と数えないようにする。
make_df <- function(shift = 0L) {
  data.frame(
    theme = rep(c("悪心", "めまい", "発疹", "徐脈", "失神", "頭痛", "不眠", "アナフィラキシー", "肝機能異常"), each = 2L),
    arm = rep(c("実薬", "プラセボ"), 9L),
    events = c(133L + shift, 95L, 61L, 40L, 30L, 14L, 14L, 6L, 3L, 1L, 88L, 86L, 22L, 25L, 2L, 0L, 9L, 8L), total = 1000L,
    serious = rep(c("N", "N", "N", "N", "Y", "N", "N", "Y", "N"), each = 2L), stringsAsFactors = FALSE
  )
}
example <- readLines("examples/ae_prespec_example.yaml", encoding = "UTF-8")
review_example <- readLines("examples/ae_class_review_example.yaml", encoding = "UTF-8")
# 例を別の report_id で書き出す。edit で中身を変える。
write_spec <- function(id, lines = example, edit = identity, name = paste0(id, ".yaml")) {
  path <- file.path(work, name)
  writeLines(edit(sub("^report_id: .*", paste("report_id:", id), lines)), path, useBytes = TRUE)
  path
}
swap <- function(from, to) function(x) {
  stopifnot(any(grepl(from, x, fixed = TRUE)))
  sub(from, to, x, fixed = TRUE)
}
wait_next_second <- function() Sys.sleep(1.1)

tryCatch({
  cat("=== 固定した記載は事前指定になる ===\n")
  df <- make_df(1L)
  spec <- write_spec("t-locked")
  review <- write_spec("t-locked", review_example, name = "t-locked.review.yaml")
  lock <- lock_prespecification(spec, "担当")
  res <- report(df, prespec_path = spec, class_review_path = review)
  rows <- html_rows(res)
  assert_true(identical(column(rows, 1L), c(rep("事前指定", 3L), "一般情報から（架空薬B 第3版）")) &&
    identical(column(rows, 2L), c("徐脈", "失神", "QT延長", "肝機能異常")), "由来の順、書かれた順に並ぶ")
  assert_true(identical(md_rows(res), rows), "HTML と Markdown の表が同じ内容になる")
  assert_true(identical(rows[[3L]][4:8], c("入力に行なし", "入力に行なし", "計算できない", "1人 / 1,000人（既定）", "計算できない")), "入力にない事象も「入力に行なし」で残る")
  assert_true(identical(column(rows, 7L)[c(1L, 2L, 4L)], c("1人 / 100人", "1人 / 1,000人", "1人 / 1,000人（既定）")), "気にする差は書かれた単位で出る")
  html <- read_text(res$html_path)
  assert_true(regexpr('id="serious-events"', html, fixed = TRUE) < regexpr('id="priority-events"', html, fixed = TRUE) &&
    regexpr('id="priority-events"', html, fixed = TRUE) < regexpr('id="ranking-guide"', html, fixed = TRUE), "重篤、重視、一覧の順に並ぶ")
  assert_true(!grepl("https?://", sub("<section id=\"ranking-guide.*", "", sub(".*<section id=\"priority-events", "", gsub("\n", " ", html)))), "新しい節に外部アドレスがない")
  serious <- xml2::xml_text(xml2::xml_find_all(xml2::read_html(html), "//table[@id='serious-events-table']/tbody/tr/td[1]"))
  assert_true(setequal(serious, c("失神", "アナフィラキシー")), "記載にない重篤な事象も別表に全件出る（列名は記載から取る）")
  for (text in c("検証された、有意であるという意味ではありません", "多重性は調整していません", "書いた人の申告です", "事前指定 3件")) {
    assert_true(grepl(text, html, fixed = TRUE) && grepl(text, read_text(res$md_path), fixed = TRUE), paste("説明:", text))
  }
  meta <- meta_of(res)
  assert_true(identical(meta$template$status, "prespecified") && identical(meta$template$sha256, lock$sha256) &&
    identical(vapply(meta$events, `[[`, character(1L), "origin"), c(rep("prespecified", 3L), "class_review")), "来歴を run_meta に残す")
  manifest <- jsonlite::read_json(file.path(res$run_output_dir, "results_manifest.json"))
  roles <- vapply(manifest$artifacts, `[[`, character(1L), "role")
  assert_true(sum(roles == "prespecification") == 2L && identical(sha256_file(file.path(res$run_output_dir, "prespec_snapshot.yaml")), lock$sha256), "使った記載の写しをマニフェストに載せる")

  cat("=== 数値は変わらない ===\n")
  plain <- report(df, serious_col = "serious")
  assert_true(identical(plain$summary_df, res$summary_df) && identical(readLines(plain$csv_path), readLines(res$csv_path)), "記載の有無で、要約の数値、U-Grade、並び順が変わらない")
  a <- jsonlite::read_json(plain$json_path)$contrasts
  b <- jsonlite::read_json(res$json_path)$contrasts
  strip <- function(x) lapply(x, function(ev) ev[setdiff(names(ev), "delta_profile")])
  differs <- names(a)[!mapply(identical, a, b[names(a)])]
  assert_true(identical(strip(a), strip(b)) && identical(differs, "徐脈__実薬_vs_プラセボ"), "変わるのは、差を足した事象の delta_profile だけ")
  point <- Filter(function(p) abs(p$delta - 0.01) < 1e-12, b[["徐脈__実薬_vs_プラセボ"]]$delta_profile)[[1L]]
  assert_true(identical(rows[[1L]][[8L]], sprintf("%.2f", point$p_rd_gt_delta)), "表の確率は正本の結果と一致する")
  assert_true(!any(grepl("origin|prespec|priority", names(res$summary_df))), "要約データに由来の列を足さない")

  cat("=== 固定がない、固定の後に変わった ===\n")
  loose <- report(make_df(2L), prespec_path = write_spec("t-loose"))
  assert_true(all(column(html_rows(loose), 1L) == "記載あり（事前と確認できず）") && grepl("固定の記録がありません", read_text(loose$md_path), fixed = TRUE), "固定がなければ事前と呼ばない")
  changed <- write_spec("t-changed")
  lock_prespecification(changed, "担当")
  write_spec("t-changed", edit = swap("心拍が下がりうる", "心拍が下がり得る"))
  before <- list.files(test_root)
  assert_true(grepl("PRESPEC_CHANGED_AFTER_LOCK", error_of(report(make_df(3L), prespec_path = changed))) && identical(list.files(test_root), before), "固定の後に1文字でも変わると、出力先を作らずに止まる")
  assert_true(grepl("PRESPEC_ALREADY_LOCKED", error_of(lock_prespecification(changed, "担当"))), "固定し直すには、改訂の指定が必要")
  relock <- lock_prespecification(changed, "担当", revise = TRUE)
  assert_true(length(relock$previous) == 1L && grepl("事前指定", column(html_rows(report(make_df(3L), prespec_path = changed)), 1L)[[1L]]), "解析の前の改訂は事前指定のままで、前の固定も記録に残る")
  seen <- write_spec("t-seen", edit = swap("group_results_seen: false", "group_results_seen: true"))
  lock_prespecification(seen, "担当")
  assert_true(all(column(html_rows(report(make_df(4L), prespec_path = seen)), 1L) == "記載あり（事前と確認できず）"), "結果を見た後の記載は、固定しても事前と呼ばない")

  cat("=== 最初の解析より後の固定と変更 ===\n")
  df5 <- make_df(5L)
  report(df5[c("theme", "arm", "events", "total")])
  wait_next_second()
  late <- write_spec("t-late")
  lock_prespecification(late, "担当")
  late_res <- report(df5[rev(seq_len(nrow(df5))), ], prespec_path = late)
  assert_true(all(column(html_rows(late_res), 1L) == "記載あり（事前と確認できず）") && grepl("最初の解析（", read_text(late_res$md_path), fixed = TRUE),
    "同じ度数の解析が先にあれば、行の順や列が違っても、後の固定は事前と呼ばない")

  df6 <- make_df(6L)
  revised <- write_spec("t-revised")
  revised_review <- write_spec("t-revised", review_example, name = "t-revised.review.yaml")
  lock_prespecification(revised, "担当")
  report(df6, prespec_path = revised)
  wait_next_second()
  write_spec("t-revised", edit = function(x) {
    x <- swap("- event: 失神", "- event: 発疹")(x)
    swap("delta: blank", "delta: {value: 5, unit: per_1000}")(x)
  })
  lock_prespecification(revised, "担当", revise = TRUE)
  second <- report(df6, prespec_path = revised, class_review_path = revised_review)
  assert_true(identical(origin_of(second, "徐脈"), "事前指定"), "変えていない事象は事前指定のまま")
  assert_true(identical(origin_of(second, "発疹"), "分析後に変更") && identical(origin_of(second, "QT延長"), "分析後に変更"), "最初の解析の後に足した事象と、差を変えた事象を区別する")
  assert_true(identical(origin_of(second, "失神"), "分析後に削除"), "最初の解析の後に消した事象も残る")
  assert_true(grepl("結果を見た後、探索的", origin_of(second, "肝機能異常"), fixed = TRUE), "結果を見た後の類薬調査は探索的とする")
  third <- report(df6, prespec_path = revised)
  assert_true(identical(origin_of(third, "発疹"), "分析後に変更"), "解析を重ねても、後から足した事象は事前指定にならない")

  native <- transform(make_df(), theme = `Encoding<-`(theme, "unknown"), arm = `Encoding<-`(arm, "unknown"))
  counts_hash <- function(d) comparison_counts_sha256(d, "theme", "arm", "events", "total")
  assert_true(identical(counts_hash(native), counts_hash(make_df())) && !identical(counts_hash(make_df(1L)), counts_hash(make_df())), "度数の指紋は、文字コードの印に左右されず、度数が違えば変わる")

  promoted <- write_spec("t-promoted")
  report(make_df(7L), prespec_path = promoted)
  wait_next_second()
  lock_prespecification(promoted, "担当")
  assert_true(identical(origin_of(report(make_df(7L), prespec_path = promoted), "徐脈"), "記載あり（事前と確認できず）"), "未固定で解析した記載は、後から固定しても事前指定にならない")

  cat("=== 空欄、なし、データからの選択 ===\n")
  no_items <- function(status) function(x) {
    start <- grep("^priority_events:", x)
    end <- grep("^class_review:", x)
    c(x[seq_len(start)], paste0("  status: ", status), "  items: []", x[end:length(x)])
  }
  blank <- write_spec("t-blank", edit = no_items("blank"))
  assert_true(all(column(html_rows(report(make_df(8L), prespec_path = blank)), 1L) == "データから（探索的）"), "空欄で一般情報もなければ、データから補う")
  with_review <- report(make_df(9L), prespec_path = blank, class_review_path = write_spec("t-blank", review_example, name = "t-blank.review.yaml"))
  assert_true(length(html_rows(with_review)) == 1L && grepl("一般情報から", origin_of(with_review, "肝機能異常"), fixed = TRUE), "一般情報があれば、データからは選ばない")
  none <- report(make_df(10L), prespec_path = write_spec("t-none", edit = no_items("none")))
  assert_true(length(html_rows(none)) == 0L && grepl("「なし」と記載されています", read_text(none$md_path), fixed = TRUE), "「なし」は補わない")
  auto <- report(make_df(11L))
  assert_true(identical(column(html_rows(auto), 2L), head(auto$summary_df$theme[auto$summary_df$rd_estimate > 0], 5L)) && length(html_rows(auto)) == 5L &&
    grepl("事前の記載はありません", read_text(auto$md_path), fixed = TRUE), "記載がなければ、一覧の順で差がプラスの上位5件まで")
  assert_true(identical(column(html_rows(report(make_df(12L)[7:14, ])), 2L), c("徐脈", "頭痛", "失神")), "差がマイナスの事象は数合わせに入れない")

  cat("=== 比較が2つ、設計を考慮した結果、評価の省略 ===\n")
  multi_df <- rbind(make_df(13L), transform(make_df(14L)[make_df(14L)$arm == "実薬", ], arm = "高用量"))
  multi <- write_spec("t-multi")
  lock_prespecification(multi, "担当")
  pairs <- column(html_rows(report(multi_df, prespec_path = multi)), 3L)
  assert_true(length(pairs) == 6L && length(rle(pairs)$values) == 2L, "比較ごとにまとめ、どの比較にも全事象を出す")
  skipped <- write_spec("t-skipped")
  no_delta <- html_rows(report(make_df(15L), prespec_path = skipped, primary_delta = NULL, allow_unevaluated = TRUE,
    class_review_path = write_spec("t-skipped", review_example, name = "t-skipped.review.yaml")))
  assert_true(identical(no_delta[[4L]][7:8], c("なし", "計算なし")) && grepl("^0\\.", no_delta[[1L]][[8L]]), "共通の差を省いた解析では、記載した差だけを計算する")
  boot <- list(inferential_semantics = "bootstrap", practical_region_support = NULL, delta_profile = list(list(delta = 0.01, p_rd_gt_delta = 0.4)))
  assert_true(identical(exceedance_text(boot, 0.01), "0.40（支持割合）") && identical(exceedance_text(boot, 0.02), "計算なし"), "計算のない差は補わず、ブートストラップは確率と呼ばない")

  cat("=== 記載と調査の不備 ===\n")
  before <- list.files(test_root)
  bad <- function(from, to, lines = example) error_of(read_prespecification(write_spec("t-bad", lines, swap(from, to))))
  assert_true(grepl("知らない項目.*detla", bad("delta: {value: 1, unit: per_100}", "detla: {value: 1, unit: per_100}")), "項目名の書き間違いを止める")
  assert_true(grepl("0より大きく", bad("{value: 1, unit: per_100}", "{value: 0, unit: per_100}")) && grepl("割合にして1以下", bad("{value: 1, unit: per_100}", "{value: 101, unit: per_100}")), "範囲外の差を止める")
  assert_true(grepl("2回書かれています: 徐脈", bad("- event: 失神", "- event: 徐脈")), "同じ事象の重複を止める")
  assert_true(grepl("引用符", bad("- event: 失神", "- event: No")), "YAMLが真偽値に変える名前を止める")
  assert_true(grepl("status が none", bad("status: specified", "status: none")), "「なし」と事象の両方がある記載を止める")
  assert_true(grepl("report_id", error_of(lock_prespecification(".agents/skills/vcd-categorical-reporting/templates/ae_prespec_template.yaml", "担当"))), "空の型のままでは固定できない")
  for (field in c("drug: 架空薬B", "label_version: 第3版", "revised_on: \"2026-05\"", "searched_on: \"2026-12-02\"")) {
    name <- sub(":.*", "", field)
    path <- write_spec("t-bad", review_example, swap(field, paste0(name, ": blank")))
    assert_true(grepl(paste0(name, ".*空欄"), error_of(read_class_review(path))), paste("類薬調査の必須項目:", name))
  }
  spec16 <- write_spec("t-mismatch")
  assert_true(grepl("SERIOUS_COLUMN_MISMATCH", error_of(report(make_df(16L), prespec_path = spec16, serious_col = "arm"))), "重篤性の列の食い違いを止める")
  assert_true(grepl("PRESPEC_REPORT_ID_MISMATCH", error_of(report(make_df(16L), prespec_path = spec16, class_review_path = review))), "別の解析の調査記録を止める")
  assert_true(grepl("INVALID_PRESPEC_DOMAIN", error_of(report(make_df(16L), prespec_path = spec16, domain = "rwd"))), "Safety 以外での指定を止める")
  writeLines("{}", prespec_lock_path(spec16, "t-mismatch"))
  assert_true(grepl("INVALID_PRESPEC_LOCK", error_of(report(make_df(16L), prespec_path = spec16))), "壊れた固定の記録を止める")
  assert_true(identical(list.files(test_root), before), "止まるときは出力先を予約しない")

  cat("=== 起動時の確認 ===\n")
  renamed <- transform(make_df(), theme = sub("徐脈", "徐脈性不整脈", theme))
  check <- check_prespecification(write_spec("t-check"), renamed)
  assert_true(identical(check$lock_status, "not_locked") && "QT延長: basis、delta" %in% check$blank, "未固定と空欄を返す")
  assert_true(identical(names(check$not_in_input), c("徐脈", "QT延長")) && identical(check$not_in_input[["徐脈"]][[1L]], "徐脈性不整脈") && length(check$not_in_input[["QT延長"]]) == 0L, "入力にない事象に、似た名前があれば候補を示す")
  assert_true(identical(check_prespecification(spec)$lock_status, "locked"), "固定済みを返す")

  cat("=== 依存と安全な表示 ===\n")
  saved <- check_r_dependencies
  check_r_dependencies <- function(required, context) stop("[ERROR] 不足: ", required, call. = FALSE)
  assert_true(grepl("不足: yaml", error_of(report(make_df(17L), prespec_path = spec))) && identical(error_of(report(make_df(17L))), "NO_ERROR"), "yaml は記載を渡したときだけ要る")
  check_r_dependencies <- saved
  hostile <- write_spec("t-hostile", edit = swap("- event: 失神", "- event: \"<script>alert(1)</script>|x\""))
  hostile_res <- report(make_df(18L), prespec_path = hostile)
  assert_true(!grepl("<script>alert(1)", read_text(hostile_res$html_path), fixed = TRUE) && grepl("<script>alert(1)</script>\\|x", read_text(hostile_res$md_path), fixed = TRUE) &&
    "<script>alert(1)</script>|x" %in% column(html_rows(hostile_res), 2L), "事象名の記号を安全に表示する")
}, finally = {
  unlink(test_root, recursive = TRUE)
  unlink(work, recursive = TRUE)
})

if (failures > 0L) stop(sprintf("失敗: %d件", failures))
cat("=== 全テスト合格 ===\n")
