source("R/affordability.R")
source("R/mortgage.R")
source("R/property_tax.R")
source("R/allocation.R")
source("R/wealth.R")
source("R/renters.R")

rules <- read.csv("config/rules.csv")
costs <- read.csv("config/costs.csv")
profiles <- read.csv("config/scenarios.csv")
dir.create("outputs/research", recursive = TRUE, showWarnings = FALSE)
save_table <- function(data, name) {
  readr::write_csv(data, file.path("outputs/research", paste0(name, ".csv")))
}

# Give both policies the same 72 fictional buyers and 64 homes.
prices <- c(225000, 250000, 275000, 300000, 320000, 345000, 370000, 400000)
offers <- allocation_options(profiles, prices, costs, rules)
plans <- c("formula", "minimum")
assignments <- dplyr::bind_rows(lapply(plans, function(plan) {
  allocate_homes(offers, plan, budget = 3000000, buyers_per_group = 24, homes_per_price = 8)
}))
groups <- dplyr::summarise(assignments, served = dplyr::n(), spent = sum(award),
                           .by = c(plan, household))
pool <- dplyr::cross_join(data.frame(plan = plans), profiles[c("household", "annual_income")])
groups <- dplyr::left_join(pool, groups, by = c("plan", "household"))
groups$served[is.na(groups$served)] <- 0
groups$spent[is.na(groups$spent)] <- 0
save_table(assignments, "assignments")
save_table(groups, "allocations")

# Use household B's assisted closing worksheet, including closing costs.
buyer <- subset(profiles, household == "B")
price <- 320000
aid <- with(buyer, maximum_award(price, annual_income, household_size, available_cash, rules))
tax <- property_tax(price, durham_rates_2026[["CAPITAL FINANCE"]])
loan <- closing_worksheet(price, buyer$available_cash, aid$award, tax$monthly_tax, costs, rules)
scenarios <- read.csv("config/wealth.csv")
wealth <- dplyr::bind_rows(lapply(seq_len(nrow(scenarios)), function(i) {
  moving_wealth(loan, scenarios[i, ], costs, rules)
}))
base <- subset(wealth, scenario == "Baseline")
wealth$reversal <- wealth$higher != base$higher[match(wealth$years, base$years)]
save_table(wealth, "wealth")

# Only this part needs prepared sales and the public Census archives.
if (!"--fictional" %in% commandArgs(trailingOnly = TRUE)) {
  options(timeout = 600)
  path <- "data/processed/purchase_scenarios.rds"
  if (!file.exists(path)) stop("Run Rscript run_analysis.R --full before estimating renters.")
  homes <- subset(readRDS(path), household == "B" & !missing_tax, select = c(sale_price, monthly_tax))
  save_table(puma_coverage(), "geography")
  estimates <- estimate_renters(durham_renters(), homes, rules, costs)
  for (name in names(estimates)) save_table(estimates[[name]], paste0("renters-", name))
}
message("Research tables saved in outputs/research/")
