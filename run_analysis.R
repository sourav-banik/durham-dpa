args <- commandArgs(trailingOnly = TRUE)

if (identical(args, "--sample")) {
  source("prepare_sample.R")
} else if (identical(args, "--full") || identical(args, c("--full", "--no-bills"))) {
  options(timeout = 600, durham.skip_bills = "--no-bills" %in% args)
  dir.create("data/raw", recursive = TRUE, showWarnings = FALSE)
  dir.create("data/processed", showWarnings = FALSE)
  dir.create("outputs", showWarnings = FALSE)

  # Run each stage with its own variables. Only saved results pass between stages.
  for (stage in c("sales", "geography", "scenarios", "summary", "sensitivity", "visuals")) {
    message("Preparing ", stage, "...")
    source(paste0("prepare_", stage, ".R"), local = new.env())
  }
} else {
  stop("Usage: Rscript run_analysis.R --sample | --full [--no-bills]", call. = FALSE)
}
