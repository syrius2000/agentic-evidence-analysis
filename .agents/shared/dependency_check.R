# .agents/shared/dependency_check.R
# 共有 R 依存関係検査モジュール
# 実行時の暗黙的外部取得（install.packages / p_load）を排除し、
# 不足パッケージを検出して親切な手動導入案内（日本語）を出力して即時停止（Fail-Fast）する。

check_r_dependencies <- function(required, context = "実行") {
  if (is.null(required) || length(required) == 0L) {
    return(invisible(TRUE))
  }
  required <- unique(as.character(required))
  required <- required[nzchar(trimws(required))]

  missing <- required[
    !vapply(required, requireNamespace, logical(1L), quietly = TRUE)
  ]

  if (length(missing) > 0L) {
    install_hint <- sprintf(
      'install.packages(c(%s))',
      paste(sprintf('"%s"', missing), collapse = ", ")
    )

    msg <- sprintf(
      paste0(
        "[ERROR] %sに必要なRパッケージが不足しています: %s\n",
        "セキュリティおよび再現性確保のため、実行時の自動インストールは行いません。\n",
        "事前に次を実行してください:\n  %s\n"
      ),
      context,
      paste(missing, collapse = ", "),
      install_hint
    )
    stop(msg, call. = FALSE)
  }

  invisible(TRUE)
}

# 日本語の文字列を含むコードは、UTF-8以外のロケール（例: 最小構成のコンテナの LC_ALL=C）では
# バイト列として扱われ、照合の失敗や "<e4>" のような文字化けを起こす。
# 呼び出し元の関数が終わるまで LC_CTYPE だけをUTF-8にし、終了時に戻す。並び順（LC_COLLATE）は変えない。
# UTF-8のロケールが使えなければ、壊れた成果物を作らずに停止する。
local_utf8_ctype <- function(
  context = "実行",
  candidates = c("C.UTF-8", "en_US.UTF-8", "ja_JP.UTF-8", "UTF-8"),
  is_utf8 = function() isTRUE(l10n_info()[["UTF-8"]]),
  frame = parent.frame()
) {
  if (is_utf8()) {
    return(invisible(FALSE))
  }
  original <- Sys.getlocale("LC_CTYPE")
  for (candidate in candidates) {
    changed <- suppressWarnings(Sys.setlocale("LC_CTYPE", candidate))
    if (nzchar(changed) && is_utf8()) {
      do.call(on.exit, list(bquote(Sys.setlocale("LC_CTYPE", .(original))), add = TRUE), envir = frame)
      return(invisible(TRUE))
    }
  }
  suppressWarnings(Sys.setlocale("LC_CTYPE", original))
  stop(sprintf(
    paste0(
      "[ERROR] %sにはUTF-8のロケールが必要です（現在の LC_CTYPE: %s）。\n",
      "環境変数 LC_ALL に C.UTF-8 などを設定して、再実行してください。\n"
    ),
    context, original
  ), call. = FALSE)
}
