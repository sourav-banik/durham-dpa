source("R/affordability.R")
source("R/mortgage.R")
source("R/property_tax.R")
source("R/scenarios.R")
source("R/sensitivity.R")

rules <- readr::read_csv("config/rules.csv", show_col_types = FALSE)
costs <- readr::read_csv("config/costs.csv", show_col_types = FALSE)
households <- readr::read_csv("config/scenarios.csv", show_col_types = FALSE)
options_table <- readr::read_csv("config/alternatives.csv", show_col_types = FALSE)
tracts <- readRDS("data/processed/tracts_2026.rds")
baseline <- readRDS("data/processed/purchase_scenarios.rds")
sales <- dplyr::distinct(baseline, sale_id, GEOID, sale_price, monthly_tax)

# Always start from the same homes, tax estimates and baseline configuration.
runs <- lapply(seq_len(nrow(options_table)), function(i) {
  option <- options_table[i, ]
  result <- run_alternative(option, sales, households, costs, rules)
  current <- result$pairs
  if (option$run == "baseline") stopifnot(identical(current, baseline))
  changes <- compare_to_baseline(option$run, current, baseline)
  list(changes = changes, settings = result$settings)
})
changes <- dplyr::bind_rows(lapply(runs, function(x) x$changes))
settings <- dplyr::bind_rows(lapply(runs, function(x) x$settings))

# Keep sale IDs locally and report household transitions and tract losses.
city <- dplyr::left_join(settings, summarize_changes(changes), by = c("run", "household"))
by_tract <- summarize_changes(changes, tracts$GEOID)
by_tract <- dplyr::left_join(options_table, by_tract, by = "run")
transitions <- dplyr::count(changes, run, household, baseline_outcome, outcome, name = "sales")
transitions <- dplyr::left_join(options_table, transitions, by = "run")
saveRDS(changes, "data/processed/sensitivity.rds")
readr::write_csv(city, "outputs/sensitivity-households.csv", na = "Unavailable")
readr::write_csv(by_tract, "outputs/sensitivity-tracts.csv", na = "Unavailable")
readr::write_csv(transitions, "outputs/sensitivity-transitions.csv")
