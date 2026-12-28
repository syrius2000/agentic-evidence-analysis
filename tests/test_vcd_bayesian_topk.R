# top_k は表示用の上位件数だけを変え、全セルの結果は変えないことを検証する

source(file.path(if (dir.exists("tests")) "tests" else ".", "helpers", "helpers_vcd_bayesian_run.R"))
root <- vcd_bayesian_test_root()
td <- vcd_bayesian_test_out(root, "topk_")
on.exit(unlink(td, recursive = TRUE), add = TRUE)

top3 <- run_vcd_bayesian_config(root, td, "top3", top_k = 3L)$results$cells
top5 <- run_vcd_bayesian_config(root, td, "top5", top_k = 5L)$results$cells

n_cells <- nrow(top3$full_data)
stopifnot(n_cells > 5L)
stopifnot(identical(top3$full_data, top5$full_data))
for (model in names(top3$by_base_model)) {
  full <- top3$by_base_model[[model]]$full_data
  stopifnot(nrow(full) == n_cells)
  stopifnot(isTRUE(all.equal(top3$by_base_model[[model]]$top_k_data, full[1:3, ], check.attributes = FALSE)))
  stopifnot(isTRUE(all.equal(top5$by_base_model[[model]]$top_k_data, full[1:5, ], check.attributes = FALSE)))
}

message("OK: top_k limits only the displayed cells")
