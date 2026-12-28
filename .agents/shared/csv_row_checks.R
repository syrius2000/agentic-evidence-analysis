# 入力CSVの行を調べ、見つけた問題を行番号付きで説明する共通関数（2次元・3次元の分析で使う）

# CSVの各データ行がファイルの何行目にあるか。空行や改行を含む値で数が合わないときは、見出しの次から順に数える
csv_row_lines <- function(path, n_rows) {
  fields <- utils::count.fields(path, sep = ",", quote = "\"", blank.lines.skip = FALSE, comment.char = "")
  lines <- which(!is.na(fields) & fields > 0L)[-1L]
  if (length(lines) == n_rows) lines else seq_len(n_rows) + 1L
}

# 空欄、空白だけの値、NAを欠測とみなす
is_missing_value <- function(values) {
  text <- trimws(as.character(values))
  is.na(text) | text %in% c("", "NA")
}

# 該当行を「3行目（-5）、7行目」の形で並べる。多いときは先頭だけを示し、残りは件数にする
describe_rows <- function(rows, row_lines, detail = rep("", length(row_lines)), max_shown = 10L) {
  shown <- utils::head(rows, max_shown)
  where <- paste0(row_lines[shown], "行目", ifelse(nzchar(detail[shown]), paste0("（", detail[shown], "）"), ""))
  more <- if (length(rows) > length(shown)) paste0(" ほか", length(rows) - length(shown), "行") else ""
  paste0(paste(where, collapse = "、"), more)
}

# 分析変数に欠測がある行を、変数ごとに返す（なければ長さ0）
find_missing_levels <- function(df, vars, row_lines = seq_len(nrow(df)) + 1L) {
  errors <- character()
  for (v in vars) {
    rows <- which(is_missing_value(df[[v]]))
    if (length(rows) > 0L) errors <- c(errors, paste0(v, ": ", describe_rows(rows, row_lines)))
  }
  errors
}

missing_levels_guide <- "欠測を1つの水準として分析するときや、水準の名前が「NA」のときは、「不明」などの別の名前に置き換えてください。分析から除くときは、該当行をCSVから除いてください。"
row_number_note <- "行番号は見出しを1行目として数えています。"
