# UTF-8 以外のロケール（LC_ALL=C）で Pass 1〜3 を通し、日本語が壊れずDashboardが封緘されることを確認する
source(".agents/skills/vcd-categorical-reporting/comparative_reporting.R")
root <- tempfile("tdd_locale_", tmpdir = Sys.getenv("REPORTING_TEST_OUTPUT", unset = "evidence_runs/vcd_categorical_reporting"))
script <- tempfile("locale_pass1_", fileext = ".R")
on_c_locale <- function(argv) {
  out <- suppressWarnings(system2(argv[[1L]], vapply(argv[-1L], shQuote, character(1L)),
                                  stdout = TRUE, stderr = TRUE, env = "LC_ALL=C"))
  status <- attr(out, "status")
  if (!is.null(status) && status != 0L) stop(paste(out, collapse = "\n"))
  invisible(out)
}
# 2テーマのうち「標識なし」はUTF-8の標識を付けず、入力の読み込み方の違いを再現する
writeLines(c(
  'args <- commandArgs(trailingOnly = TRUE)',
  'source(".agents/skills/vcd-categorical-reporting/comparative_reporting.R")',
  'ctype <- Sys.getlocale("LC_CTYPE")',
  'if (isTRUE(l10n_info()[["UTF-8"]])) stop("test must start outside UTF-8")',
  'marked <- "\\u4e8b\\u8c61"',
  'unmarked <- rawToChar(as.raw(c(0xe7, 0x99, 0xba, 0xe7, 0x86, 0xb1)))',
  'fixture <- data.frame(theme = rep(c(marked, unmarked), each = 2L), arm = rep(c("Drug", "Placebo"), 2L),',
  '                      events = c(4L, 0L, 3L, 1L), total = 20L)',
  'generate_comparative_report(fixture, target_arm = "Drug", reference_arm = "Placebo",',
  '                            contrast_mode = "explicit", output_dir = args[[1L]])',
  'if (!identical(Sys.getlocale("LC_CTYPE"), ctype)) stop("LC_CTYPE was not restored")'
), script)
on_c_locale(c("Rscript", script, root))
run <- list.files(root, pattern = "^run_", full.names = TRUE)
stopifnot(length(run) == 1L)
handover <- jsonlite::read_json(file.path(run, "run_handover.json"), simplifyVector = FALSE)
writeLines(c("# 要約", "", "**結論**：Drug群で多い。", "", "| 事象 | 件数 |", "|---|---:|", "| 発熱 | 3 |"),
           file.path(get_run_staging_dir(run), "executive_summary.md"), useBytes = TRUE)
on_c_locale(unlist(handover$next_actions$pass2_ai$finalize$argv, use.names = FALSE))
on_c_locale(unlist(handover$next_actions$pass3$argv, use.names = FALSE))

read_utf8 <- function(name) paste(readLines(file.path(run, name), warn = FALSE, encoding = "UTF-8"), collapse = "\n")
outputs <- vapply(c("comparative_evidence.json", "comparative_summary.csv", "comparative_report.md", "dashboard_preview.html", "dashboard.html"),
                  read_utf8, character(1L))
doc <- xml2::read_html(outputs[["dashboard.html"]])
data <- jsonlite::fromJSON(xml2::xml_text(xml2::xml_find_first(doc, "//script[@id='comparative-summary-data']")))
no_locale <- tryCatch(
  {local_utf8_ctype("テスト", candidates = "no_such_locale", is_utf8 = function() FALSE); "OK"},
  error = conditionMessage
)
checks <- c(
  themes_kept = all(vapply(outputs, function(x) grepl("事象", x, fixed = TRUE) && grepl("発熱", x, fixed = TRUE), logical(1L))),
  no_byte_escapes = !any(grepl("(<|\\\\u003c)[0-9a-f]{2}(>|\\\\u003e)", outputs)),
  embedded_data = setequal(data$theme, c("事象", "発熱")),
  summary = grepl("<strong>結論</strong>：Drug群で多い。", outputs[["dashboard.html"]], fixed = TRUE),
  sealed = identical(read_run_control(run)$run_state, "sealed"),
  manifest = isTRUE(verify_results_manifest(run)$valid),
  unavailable_locale_stops = grepl("UTF-8", no_locale, fixed = TRUE) && grepl("LC_ALL", no_locale, fixed = TRUE)
)
print(checks)
if (!all(checks)) stop("Reporting locale contract failed")
