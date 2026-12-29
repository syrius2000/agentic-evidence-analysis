# .agents/skills/vcd-categorical-reporting/prespecification.R
# 有害事象の「事前の記載」（YAML）の読み込み、検証、固定、照合と、「重視する事象」の表の行づくり。
# 質問とネット接続はしない。聞くことと調べることは SKILL.md の手順で行う。

PRESPEC_SCHEMA_VERSION <- "ae-prespec-v1"
CLASS_REVIEW_SCHEMA_VERSION <- "ae-class-review-v1"
PRESPEC_LOCK_SCHEMA_VERSION <- "ae-prespec-lock-v1"
DATA_DRIVEN_MAX <- 5L
PRESPEC_DELTA_SCALE <- c(proportion = 1, per_100 = 100, per_1000 = 1000)

# 由来の表示名。表の並びもこの順にする。
PRIORITY_ORIGINS <- c(
  prespecified = "事前指定",
  unconfirmed = "記載あり（事前と確認できず）",
  changed_after_analysis = "分析後に変更",
  removed_after_analysis = "分析後に削除",
  class_review = "一般情報から",
  class_review_after_analysis = "一般情報から（結果を見た後、探索的）",
  data_driven = "データから（探索的）"
)

prespec_stop <- function(code, ...) stop(sprintf("[%s] ", code), ..., call. = FALSE)

is_blank_value <- function(x) {
  is.null(x) || length(x) == 0L || (is.atomic(x) && length(x) == 1L && (is.na(x) || trimws(as.character(x)) %in% c("", "blank")))
}

# --- 読み込みと検証 ---

read_prespec_yaml <- function(path, label) {
  if (!is.character(path) || length(path) != 1L || is.na(path) || !file.exists(path) || dir.exists(path)) {
    prespec_stop("MISSING_PRESPEC_FILE", label, "のファイルが見つかりません")
  }
  check_r_dependencies("yaml", "事前テンプレートの読み込み")
  value <- tryCatch(
    yaml::yaml.load(paste(readLines(path, warn = FALSE, encoding = "UTF-8"), collapse = "\n"), eval.expr = FALSE),
    error = function(e) prespec_stop("INVALID_PRESPEC", label, "をYAMLとして読めません: ", conditionMessage(e))
  )
  if (!is.list(value) || is.null(names(value))) prespec_stop("INVALID_PRESPEC", label, "は「項目名: 値」の形で書いてください")
  value
}

# 書き間違えた項目名を黙って無視しない。
check_known_keys <- function(x, known, where) {
  if (!is.list(x) || is.null(names(x))) prespec_stop("INVALID_PRESPEC", where, " は「項目名: 値」の形で書いてください")
  unknown <- setdiff(names(x), known)
  if (length(unknown)) prespec_stop("INVALID_PRESPEC", where, " に知らない項目があります: ", paste(unknown, collapse = "、"))
}

# 1つの文字列。空欄は NULL。YAML が真偽値に変える No などは、名前が変わるので受け取らない。
prespec_text <- function(x, where, required = FALSE) {
  if (is_blank_value(x)) {
    if (required) prespec_stop("INVALID_PRESPEC", where, " が空欄です")
    return(NULL)
  }
  if (!is.atomic(x) || length(x) != 1L || is.logical(x)) {
    prespec_stop("INVALID_PRESPEC", where, " には1つの文字列が必要です（Yes や No は引用符で囲んでください）")
  }
  trimws(as.character(x))
}

prespec_flag <- function(x, where) {
  if (is_blank_value(x)) return(NA)
  if (!is.logical(x) || length(x) != 1L) prespec_stop("INVALID_PRESPEC", where, " には true か false を書いてください")
  x
}

prespec_status <- function(x, choices, where) {
  value <- prespec_text(x, where) %||% "blank"
  if (!value %in% choices) prespec_stop("INVALID_PRESPEC", where, " には ", paste(choices, collapse = "、"), " のどれかを書いてください")
  value
}

prespec_report_id <- function(x) {
  value <- prespec_text(x, "report_id", required = TRUE)
  if (!grepl("^[A-Za-z0-9][A-Za-z0-9_-]{0,63}$", value)) {
    prespec_stop("INVALID_PRESPEC", "report_id には英数字、ハイフン、下線だけを使ってください（64文字まで）")
  }
  value
}

# 気にする差。書かれた単位を表示用に残し、計算用に割合へ直す。空欄は NULL。
prespec_delta <- function(x, where) {
  if (is_blank_value(x)) return(NULL)
  check_known_keys(x, c("value", "unit"), where)
  unit <- prespec_text(x$unit, paste0(where, " の unit"), required = TRUE)
  if (!unit %in% names(PRESPEC_DELTA_SCALE)) {
    prespec_stop("INVALID_PRESPEC", where, " の unit には ", paste(names(PRESPEC_DELTA_SCALE), collapse = "、"), " のどれかを書いてください")
  }
  value <- x$value
  if (!is.numeric(value) || length(value) != 1L || !is.finite(value) || value <= 0 || value / PRESPEC_DELTA_SCALE[[unit]] > 1) {
    prespec_stop("INVALID_PRESPEC", where, " の value には、0より大きく、割合にして1以下の数が必要です")
  }
  list(value = as.numeric(value), unit = unit, proportion = as.numeric(value) / PRESPEC_DELTA_SCALE[[unit]])
}

read_prespecification <- function(path) {
  x <- read_prespec_yaml(path, "事前の記載")
  check_known_keys(x, c("schema_version", "report_id", "study", "population", "written_by", "agreed_by", "written_on",
    "group_results_seen", "seriousness_column", "priority_events", "class_review"), "事前の記載")
  if (!identical(x$schema_version, PRESPEC_SCHEMA_VERSION)) {
    prespec_stop("INVALID_PRESPEC", "schema_version には ", PRESPEC_SCHEMA_VERSION, " が必要です")
  }
  priority <- x$priority_events %||% list(status = "blank")
  check_known_keys(priority, c("status", "items"), "priority_events")
  status <- prespec_status(priority$status, c("specified", "none", "blank"), "priority_events の status")
  raw_items <- if (is_blank_value(priority$items)) list() else priority$items
  if (!is.list(raw_items) || !is.null(names(raw_items))) prespec_stop("INVALID_PRESPEC", "priority_events の items は「- event: 名前」の並びで書いてください")
  if (status == "specified" && length(raw_items) == 0L) prespec_stop("INVALID_PRESPEC", "status が specified なのに、事象が1件も書かれていません")
  if (status != "specified" && length(raw_items) > 0L) prespec_stop("INVALID_PRESPEC", "事象が書かれているのに、status が ", status, " です。specified にしてください")
  items <- lapply(seq_along(raw_items), function(i) {
    where <- sprintf("priority_events の%d件目", i)
    item <- raw_items[[i]]
    check_known_keys(item, c("event", "reason", "basis", "delta"), where)
    list(
      event = prespec_text(item$event, paste0(where, "の event"), required = TRUE),
      reason = prespec_text(item$reason, paste0(where, "の reason")),
      basis = prespec_text(item$basis, paste0(where, "の basis")),
      delta = prespec_delta(item$delta, paste0(where, "の delta"))
    )
  })
  events <- vapply(items, `[[`, character(1L), "event")
  if (anyDuplicated(events)) prespec_stop("INVALID_PRESPEC", "同じ事象が2回書かれています: ", paste(unique(events[duplicated(events)]), collapse = "、"))
  review <- x$class_review %||% list(status = "blank")
  check_known_keys(review, c("status", "drugs"), "class_review")
  list(
    report_id = prespec_report_id(x$report_id),
    group_results_seen = prespec_flag(x$group_results_seen, "group_results_seen"),
    seriousness_column = prespec_text(x$seriousness_column, "seriousness_column"),
    priority_status = status,
    items = stats::setNames(items, events),
    class_review = list(
      status = prespec_status(review$status, c("requested", "none", "blank"), "class_review の status"),
      drugs = if (is_blank_value(review$drugs)) character() else vapply(as.list(review$drugs), prespec_text, character(1L), where = "class_review の drugs", required = TRUE)
    ),
    sha256 = sha256_file(path)
  )
}

# 類薬調査の記録。どの薬の、いつの版かが分からない記録は使わない。
read_class_review <- function(path) {
  x <- read_prespec_yaml(path, "類薬調査の記録")
  check_known_keys(x, c("schema_version", "report_id", "searched_on", "group_results_seen", "mapping_confirmed_by", "sources"), "類薬調査の記録")
  if (!identical(x$schema_version, CLASS_REVIEW_SCHEMA_VERSION)) {
    prespec_stop("INVALID_PRESPEC", "類薬調査の記録の schema_version には ", CLASS_REVIEW_SCHEMA_VERSION, " が必要です")
  }
  if (!is.list(x$sources) || !is.null(names(x$sources)) || length(x$sources) == 0L) prespec_stop("INVALID_PRESPEC", "類薬調査の記録に sources がありません")
  sources <- lapply(seq_along(x$sources), function(i) {
    where <- sprintf("sources の%d件目", i)
    s <- x$sources[[i]]
    check_known_keys(s, c("drug", "label_version", "revised_on", "section", "url", "events"), where)
    raw_events <- if (is_blank_value(s$events)) list() else s$events
    if (!is.list(raw_events) || !is.null(names(raw_events))) prespec_stop("INVALID_PRESPEC", where, "の events は「- label_term: 名前」の並びで書いてください")
    list(
      drug = prespec_text(s$drug, paste0(where, "の drug"), required = TRUE),
      label_version = prespec_text(s$label_version, paste0(where, "の label_version"), required = TRUE),
      revised_on = prespec_text(s$revised_on, paste0(where, "の revised_on"), required = TRUE),
      section = prespec_text(s$section, paste0(where, "の section"), required = TRUE),
      events = lapply(seq_along(raw_events), function(j) {
        at <- sprintf("%sの events の%d件目", where, j)
        check_known_keys(raw_events[[j]], c("label_term", "event"), at)
        term <- prespec_text(raw_events[[j]]$label_term, paste0(at, "の label_term"), required = TRUE)
        # 入力に対応する事象がなければ、添付文書の用語のまま残す。
        list(label_term = term, event = prespec_text(raw_events[[j]]$event, paste0(at, "の event")) %||% term)
      })
    )
  })
  # 同じ事象が複数の薬にあれば1行にまとめ、薬と版をすべて並べる。
  events <- list()
  for (s in sources) for (e in s$events) {
    events[[e$event]] <- unique(c(events[[e$event]], sprintf("%s %s", s$drug, s$label_version)))
  }
  list(
    report_id = prespec_report_id(x$report_id),
    searched_on = prespec_text(x$searched_on, "searched_on", required = TRUE),
    group_results_seen = prespec_flag(x$group_results_seen, "類薬調査の記録の group_results_seen"),
    mapping_confirmed_by = prespec_text(x$mapping_confirmed_by, "mapping_confirmed_by", required = TRUE),
    sources = sources, events = events, sha256 = sha256_file(path)
  )
}

# --- 固定（指紋と日時の記録） ---

prespec_lock_path <- function(path, report_id) file.path(dirname(path), paste0(report_id, ".lock.json"))

prespec_now <- function() format(Sys.time(), "%Y-%m-%dT%H:%M:%S%z", tz = "Asia/Tokyo")

# レポートに出す日時。例: 2026-12-01 10:00 JST
prespec_time_text <- function(x) format(prespec_time(x), "%Y-%m-%d %H:%M JST", tz = "Asia/Tokyo")

prespec_time <- function(x) {
  if (!is.character(x) || length(x) != 1L || is.na(x)) return(as.POSIXct(NA))
  as.POSIXct(x, format = "%Y-%m-%dT%H:%M:%S%z", tz = "Asia/Tokyo")
}

read_prespec_lock <- function(path, spec) {
  lock_path <- prespec_lock_path(path, spec$report_id)
  if (!file.exists(lock_path)) return(NULL)
  lock <- tryCatch(jsonlite::read_json(lock_path), error = function(e) NULL)
  if (!is.list(lock) || !identical(lock$schema_version, PRESPEC_LOCK_SCHEMA_VERSION) || !identical(lock$report_id, spec$report_id) ||
    !is.character(lock$sha256) || !grepl("^[0-9a-f]{64}$", lock$sha256) || is.na(prespec_time(lock$locked_at_jst))) {
    prespec_stop("INVALID_PRESPEC_LOCK", "固定の記録が壊れているか、別の記載のものです: ", basename(lock_path))
  }
  lock
}

# 記載の内容を固定する。固定した後に変えた記載は、revise = TRUE のときだけ固定し直す（前の記録も残す）。
lock_prespecification <- function(path, locked_by, revise = FALSE) {
  local_utf8_ctype("事前の記載の固定")
  spec <- read_prespecification(path)
  locked_by <- prespec_text(locked_by, "locked_by", required = TRUE)
  if (is.na(spec$group_results_seen)) prespec_stop("INVALID_PRESPEC", "固定の前に、group_results_seen に true か false を書いてください")
  old <- read_prespec_lock(path, spec)
  if (!is.null(old)) {
    if (identical(old$sha256, spec$sha256)) return(invisible(old))
    if (!isTRUE(revise)) prespec_stop("PRESPEC_ALREADY_LOCKED", "すでに固定した記載が変わっています。改訂として固定し直すときだけ revise = TRUE を指定してください")
  }
  lock <- list(
    schema_version = PRESPEC_LOCK_SCHEMA_VERSION, report_id = spec$report_id, sha256 = spec$sha256,
    locked_at_jst = prespec_now(), locked_by = locked_by, group_results_seen = spec$group_results_seen,
    previous = c(old$previous, if (!is.null(old)) list(old[c("sha256", "locked_at_jst", "locked_by")]))
  )
  atomic_run_json(lock, prespec_lock_path(path, spec$report_id))
  invisible(lock)
}

# --- 最初の解析の特定と、記載の扱いの判定 ---

# 行や列の順番、付け足した列に左右されない、度数だけの指紋。
comparison_counts_sha256 <- function(df, theme_col, group_col, events_col, total_col) {
  rows <- enc2utf8(paste(df[[theme_col]], df[[group_col]], df[[events_col]], df[[total_col]], sep = "\t"))
  # 日本語の並び順や文字コードの印に左右されないよう、行ごとの指紋にしてから並べる。
  rows <- sort(vapply(rows, digest::digest, character(1L), algo = "sha256", serialize = FALSE, USE.NAMES = FALSE), method = "radix")
  digest::digest(paste(rows, collapse = "\n"), algo = "sha256", serialize = FALSE)
}

# 過去の解析を探す。first は同じ report_id か同じ度数の、first_report は同じ report_id の、いちばん古いもの。
find_first_analyses <- function(report_id, counts_sha256, data_frame_sha256) {
  root <- resolve_skill_output_root("vcd-categorical-reporting")
  first <- first_report <- NULL
  unreadable <- 0L
  for (file in list.files(root, "^run_meta\\.json$", recursive = TRUE, full.names = TRUE)) {
    meta <- tryCatch(jsonlite::read_json(file), error = function(e) NULL)
    created <- prespec_time(meta$timestamps$created)
    if (is.null(meta) || is.na(created)) {
      unreadable <- unreadable + 1L
      next
    }
    record <- meta$prespecification
    same_report <- identical(record$report_id, report_id)
    if (!same_report && !identical(record$counts_sha256, counts_sha256) && !identical(meta$data_frame_sha256, data_frame_sha256)) next
    run <- list(created = created, created_jst = meta$timestamps$created, dir = dirname(file), record = record,
      run = substring(dirname(file), nchar(root) + 2L))
    if (is.null(first) || created < first$created) first <- run
    if (same_report && (is.null(first_report) || created < first_report$created)) first_report <- run
  }
  list(first = first, first_report = first_report, unreadable = unreadable)
}

# 最初の解析に残した写し。指紋が合わない写しは使わない。
first_analysis_snapshot <- function(run, part, reader) {
  record <- run$record[[part]]
  if (is.null(record$snapshot) || is.null(record$sha256)) return(NULL)
  path <- file.path(run$dir, basename(record$snapshot))
  if (!file.exists(path) || !identical(sha256_file(path), record$sha256)) return(NULL)
  tryCatch(reader(path), error = function(e) NULL)
}

same_item <- function(a, b) identical(a[c("event", "reason", "basis", "delta")], b[c("event", "reason", "basis", "delta")])

# 記載と類薬調査を読み、事象ごとの由来を決める。run の出力先を予約する前に呼ぶ。
resolve_prespecification <- function(prespec_path, class_review_path, counts_sha256, data_frame_sha256) {
  if (is.null(prespec_path) && is.null(class_review_path)) {
    return(list(record = list(source = "not_provided", counts_sha256 = counts_sha256), items = list(), priority_status = "not_provided"))
  }
  spec <- if (!is.null(prespec_path)) read_prespecification(prespec_path)
  review <- if (!is.null(class_review_path)) read_class_review(class_review_path)
  if (!is.null(spec) && !is.null(review) && !identical(spec$report_id, review$report_id)) {
    prespec_stop("PRESPEC_REPORT_ID_MISMATCH", "事前の記載と類薬調査の記録で、report_id が違います")
  }
  report_id <- (spec %||% review)$report_id
  lock <- if (!is.null(spec)) read_prespec_lock(prespec_path, spec)
  if (!is.null(lock) && !identical(lock$sha256, spec$sha256)) {
    prespec_stop("PRESPEC_CHANGED_AFTER_LOCK", "固定した後に、事前の記載が変わっています。固定した版に戻すか、改訂として ",
      "lock_prespecification(..., revise = TRUE) で固定し直してください")
  }
  found <- find_first_analyses(report_id, counts_sha256, data_frame_sha256)
  first <- found$first
  # この記載を最初に使った解析があれば、その時点の写しと判定を基準にする。
  basis_run <- if (!is.null(spec) && !is.null(found$first_report$record$template)) found$first_report
  baseline <- first_analysis_snapshot(basis_run, "template", read_prespecification)

  # 記載が「事前」と確認できない理由。確認できれば NULL。
  problem <- if (is.null(spec)) {
    NULL
  } else if (is.null(lock)) {
    "固定の記録がありません。"
  } else if (!identical(spec$group_results_seen, FALSE) || !identical(lock$group_results_seen, FALSE)) {
    "群別の結果を見る前に書いたという申告がありません。"
  } else if (!is.null(basis_run)) {
    # 最初の解析の時点で「事前」と確認できなかった記載は、後から固定しても「事前」にならない。
    if (is.null(baseline)) {
      "最初の解析に残した記載の写しを確かめられません。"
    } else if (!identical(basis_run$record$template$status, "prespecified")) {
      sprintf("最初の解析（%s）の時点で、事前の記載と確認できていません。", prespec_time_text(basis_run$created_jst))
    }
  } else if (!is.null(first) && !(prespec_time(lock$locked_at_jst) < first$created)) {
    sprintf("固定したのが、最初の解析（%s）より後です。", prespec_time_text(first$created_jst))
  }
  status <- if (is.null(problem)) "prespecified" else "unconfirmed"

  items <- list()
  add <- function(event, origin, delta = NULL, detail = NULL) {
    items[[length(items) + 1L]] <<- list(event = event, origin = origin, delta = delta, detail = detail)
  }
  notes <- character()
  if (!is.null(spec)) {
    for (item in spec$items) {
      changed <- !is.null(baseline) && !same_item(item, baseline$items[[item$event]])
      add(item$event, if (changed) "changed_after_analysis" else status, item$delta)
    }
    for (item in baseline$items[setdiff(names(baseline$items), names(spec$items))]) add(item$event, "removed_after_analysis", item$delta)
    if (spec$priority_status == "none") notes <- c(notes, "重視する事象は「なし」と記載されています。ほかの段では補っていません。")
    if (spec$class_review$status == "requested" && is.null(review)) notes <- c(notes, "類薬調査を行う記載がありますが、調査の記録が渡されていません。")
    unsearched <- setdiff(spec$class_review$drugs, vapply(review$sources, `[[`, character(1L), "drug"))
    if (!is.null(review) && length(unsearched)) notes <- c(notes, paste0("記載にあるのに、調査の記録にない類薬があります: ", paste(unsearched, collapse = "、")))
  }
  if (!is.null(review)) {
    # 最初の解析より前に調べてあった事象だけを、結果を見る前の一般情報とする。
    known <- if (identical(found$first_report$record$class_review$status, "before_results")) {
      names(first_analysis_snapshot(found$first_report, "class_review", read_class_review)$events)
    }
    written <- vapply(items, `[[`, character(1L), "event")
    for (event in setdiff(names(review$events), written)) {
      before <- identical(review$group_results_seen, FALSE) && (is.null(first) || event %in% known)
      add(event, if (before) "class_review" else "class_review_after_analysis", detail = paste(review$events[[event]], collapse = "、"))
    }
    if (length(review$events) == 0L) notes <- c(notes, "類薬調査で、該当する事象はありませんでした。")
  }
  if (found$unreadable > 0L) notes <- c(notes, sprintf("読めない過去の解析記録が%d件あり、最初の解析の特定に使えていません。", found$unreadable))

  list(
    items = items, notes = notes, problem = problem, lock = lock, spec = spec, review = review,
    priority_status = if (is.null(spec)) "not_provided" else spec$priority_status,
    record = list(
      source = "provided", report_id = report_id, counts_sha256 = counts_sha256,
      template = if (!is.null(spec)) list(status = status, reason = problem, sha256 = spec$sha256,
        locked_at_jst = lock$locked_at_jst, snapshot = "prespec_snapshot.yaml"),
      class_review = if (!is.null(review)) list(
        status = if (identical(review$group_results_seen, FALSE) && is.null(first)) "before_results" else "after_or_unknown",
        sha256 = review$sha256, searched_on = review$searched_on, snapshot = "class_review_snapshot.yaml"),
      first_analysis = if (!is.null(first)) list(run = first$run, created = first$created_jst)
    )
  )
}

# 事象ごとの差を、その事象の感度候補にだけ足す。主閾値と U-Grade には使わない。
event_delta_thresholds <- function(prespec, event, delta_thresholds) {
  extra <- unlist(lapply(prespec$items, function(item) if (identical(item$event, event)) item$delta$proportion))
  if (is.null(extra)) delta_thresholds else unique(c(delta_thresholds, extra))
}

# 使った記載の写しを run に残し、マニフェストに載せる項目を返す。
save_prespec_snapshots <- function(prespec, prespec_path, class_review_path, run_output_dir) {
  parts <- list(template = prespec_path, class_review = class_review_path)
  lapply(unname(Filter(function(part) !is.null(parts[[part]]), names(parts))), function(part) {
    record <- prespec$record[[part]]
    target <- file.path(run_output_dir, record$snapshot)
    if (!file.copy(parts[[part]], target, overwrite = FALSE)) prespec_stop("PRESPEC_SNAPSHOT_FAILED", "記載の写しを保存できません")
    if (!identical(sha256_file(target), record$sha256)) prespec_stop("PRESPEC_CHANGED_DURING_RUN", "解析の途中で記載が変わりました")
    list(path = record$snapshot, role = "prespecification")
  })
}

# --- 「重視する事象」の表 ---

PRIORITY_TABLE_HEADER <- c("由来", "事象", "比較", "対象群（発現 / 対象人数）", "対照群（発現 / 対象人数）",
  "100人あたりの差 [区間]", "気にする差 δ", "差がδを超える確率")

# 事前の記載も一般情報もないときだけ、一覧の上位（差がプラス）を比較ごとに選ぶ。
data_driven_events <- function(summary_df, target, reference) {
  hit <- summary_df$target_arm == target & summary_df$reference_arm == reference & summary_df$rd_estimate > 0
  utils::head(as.character(summary_df$theme[hit %in% TRUE]), DATA_DRIVEN_MAX)
}

format_delta <- function(value, unit) {
  switch(unit, per_100 = sprintf("%g人 / 100人", value), per_1000 = sprintf("%g人 / 1,000人", value), sprintf("%g人 / 1,000人", value * 1000))
}

# 比較ごとに、由来の順、書かれた順で並べる。戻り値は表示する文字列の行と、来歴の記録。
build_priority_rows <- function(prespec, summary_df, evidence_list, contrast_pairs, primary_delta, delta_is_default, counts_for, zero_mark) {
  use_data <- length(prespec$items) == 0L && !identical(prespec$priority_status, "none")
  items <- prespec$items[order(match(vapply(prespec$items, `[[`, character(1L), "origin"), names(PRIORITY_ORIGINS)))]
  cells <- list()
  events <- list()
  for (cp in contrast_pairs) {
    if (use_data) items <- lapply(data_driven_events(summary_df, cp$target, cp$reference), function(event) list(event = event, origin = "data_driven"))
    for (item in items) {
      row <- summary_df[summary_df$theme == item$event & summary_df$target_arm == cp$target & summary_df$reference_arm == cp$reference, , drop = FALSE]
      ev <- evidence_list[[sprintf("%s__%s_vs_%s", item$event, cp$target, cp$reference)]]
      count_text <- function(x) if (anyNA(x)) "入力に行なし" else sprintf("%d / %d", as.integer(x[[1L]]), as.integer(x[[2L]]))
      delta <- item$delta$proportion %||% primary_delta
      delta_text <- if (!is.null(item$delta)) {
        format_delta(item$delta$value, item$delta$unit)
      } else if (is.null(primary_delta)) {
        "なし"
      } else {
        paste0(format_delta(primary_delta, "proportion"), if (delta_is_default) "（既定）" else "（この解析の共通値）")
      }
      computed <- nrow(row) == 1L && !is.na(row$rd_estimate)
      cells[[length(cells) + 1L]] <- c(
        paste0(PRIORITY_ORIGINS[[item$origin]], if (!is.null(item$detail)) sprintf("（%s）", item$detail)),
        item$event, sprintf("%s vs %s", cp$target, cp$reference),
        count_text(if (nrow(row) == 1L) c(row$target_events, row$target_total) else counts_for(item$event, cp$target)),
        count_text(if (nrow(row) == 1L) c(row$reference_events, row$reference_total) else counts_for(item$event, cp$reference)),
        if (!computed) {
          "計算できない"
        } else {
          sprintf("%+.2f [%+.2f, %+.2f]%s", 100 * row$rd_estimate, 100 * row$rd_interval_lower, 100 * row$rd_interval_upper,
            if (isTRUE(interval_includes_zero(row$rd_interval_lower, row$rd_interval_upper))) paste0(" ", zero_mark) else "")
        },
        delta_text,
        if (!computed) "計算できない" else exceedance_text(ev, delta)
      )
      if (!item$event %in% vapply(events, `[[`, character(1L), "event")) {
        events[[length(events) + 1L]] <- list(event = item$event, origin = item$origin, delta = item$delta$proportion)
      }
    }
  }
  list(cells = cells, events = events)
}

# P(RD > δ)。正本の結果から読むだけで、再計算はしない。ブートストラップでは確率ではなく支持割合。
exceedance_text <- function(ev, delta) {
  if (is.null(delta)) return("計算なし")
  support <- ev$practical_region_support
  value <- if (!is.null(support$primary_delta) && isTRUE(abs(support$primary_delta - delta) < 1e-12)) {
    support$target_excess
  } else {
    point <- Filter(function(p) isTRUE(abs(p$delta - delta) < 1e-12), ev$delta_profile)
    if (length(point)) point[[1L]]$p_rd_gt_delta
  }
  if (is.null(value) || is.na(value)) return("計算なし")
  text <- if (value > 0.995) "> 0.99" else if (value < 0.005) "< 0.01" else sprintf("%.2f", value)
  paste0(text, if (identical(ev$inferential_semantics, "bootstrap")) "（支持割合）" else "")
}

# 表の前に置く説明。HTML と Markdown で同じ文を使う。
priority_section_notes <- function(prespec, events, zero_mark) {
  origins <- vapply(events, `[[`, character(1L), "origin")
  used <- names(PRIORITY_ORIGINS)[names(PRIORITY_ORIGINS) %in% origins]
  template <- prespec$record$template
  c(
    if (is.null(template)) {
      "事前の記載はありません。"
    } else if (is.null(prespec$problem)) {
      sprintf("事前の記載 %s を使いました（固定 %s、指紋の先頭 %s）。", prespec$record$report_id, prespec_time_text(template$locked_at_jst), substr(template$sha256, 1L, 12L))
    } else {
      sprintf("事前の記載 %s を使いましたが、事前に書いたと確認できません。%s", prespec$record$report_id, prespec$problem)
    },
    if (length(used)) paste0("事象の数: ", paste(sprintf("%s %d件", PRIORITY_ORIGINS[used], vapply(used, function(o) sum(origins == o), integer(1L))), collapse = "、"), "。"),
    if (length(events) == 0L && !identical(prespec$priority_status, "none")) "差がプラスの事象がないため、載せる事象がありません。",
    if (length(events)) "由来は「いつ、何を根拠に選んだか」です。結果の確かさは表しません。事前指定でも、検証された、有意であるという意味ではありません。多重性は調整していません。",
    if ("prespecified" %in% used) "「群別の結果を見る前に書いた」は、書いた人の申告です。ほかの場所で先に見た結果までは確かめられません。",
    if (any(c("unconfirmed", "changed_after_analysis", "removed_after_analysis") %in% used)) "事前と確認できない記載と、最初の解析の後に変えた、または消した記載は、探索的な結果として読んでください。",
    if ("class_review" %in% used) "一般情報からの事象は、このデータとは別の根拠で選びましたが、事前指定ではありません。添付文書の頻度は対象の集団が違うことがあるので、この表の頻度と並べて比べないでください。",
    if ("data_driven" %in% used) sprintf("事前の記載も一般情報もないため、差がプラスの上位%d件までをデータから選びました。これから確かめる候補で、同じデータで裏付けられたものではありません。", DATA_DRIVEN_MAX),
    if (length(events)) sprintf("%s の意味は、下の一覧の説明と同じです。重篤な事象は、この表に関係なく上の別表に全件あります。", zero_mark),
    prespec$notes
  )
}

# --- 起動時の確認（SKILL.md の手順で使う） ---

# 記載の状態、空欄、入力にない事象名を返す。何も書き換えない。
check_prespecification <- function(prespec_path, df = NULL, theme_col = "theme") {
  local_utf8_ctype("事前の記載の確認")
  spec <- read_prespecification(prespec_path)
  lock <- read_prespec_lock(prespec_path, spec)
  blank <- c(
    if (spec$priority_status == "blank") "priority_events",
    if (is.null(spec$seriousness_column)) "seriousness_column",
    if (is.na(spec$group_results_seen)) "group_results_seen",
    if (spec$class_review$status == "blank") "class_review"
  )
  for (item in spec$items) {
    empty <- c("reason", "basis", "delta")[vapply(item[c("reason", "basis", "delta")], is.null, logical(1L))]
    if (length(empty)) blank <- c(blank, sprintf("%s: %s", item$event, paste(empty, collapse = "、")))
  }
  themes <- if (!is.null(df)) unique(as.character(df[[theme_col]]))
  missing_events <- if (!is.null(df)) setdiff(names(spec$items), themes) else character()
  list(
    report_id = spec$report_id,
    lock_status = if (is.null(lock)) "not_locked" else if (identical(lock$sha256, spec$sha256)) "locked" else "changed_after_lock",
    locked_at_jst = lock$locked_at_jst,
    group_results_seen = spec$group_results_seen,
    blank = blank,
    # 同じ文字を含む名前を、似た順に候補として示すだけで、置き換えない。
    not_in_input = stats::setNames(lapply(missing_events, function(event) {
      partial <- utils::adist(event, themes, partial = TRUE)[1L, ]
      ranked <- order(partial, utils::adist(event, themes)[1L, ])
      utils::head(themes[ranked[partial[ranked] < nchar(event)]], 3L)
    }), missing_events)
  )
}
