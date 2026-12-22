source("R/affordability.R")
source("R/mortgage.R")
source("R/scenarios.R")
source("R/property_tax.R")

rules <- readr::read_csv("config/rules.csv", show_col_types = FALSE)
costs <- readr::read_csv("config/costs.csv", show_col_types = FALSE)
households <- readr::read_csv("config/scenarios.csv", show_col_types = FALSE)

# Compare both financing options for household B on the same example home.
buyer <- subset(households, household == "B")
price <- 320000
assessment <- 320000
rate <- durham_rates_2026[["CAPITAL FINANCE"]]
tax <- property_tax(assessment, rate)
award <- maximum_award(price, buyer$annual_income, buyer$household_size, buyer$available_cash, rules)
worksheet <- closing_worksheet(price, buyer$available_cash, c(award$award, 0),
                               tax$monthly_tax, costs, rules)
worksheet <- data.frame(option = c("assisted", "unassisted"), assessment,
                        rate_per_100 = rate, worksheet)
readr::write_csv(worksheet, "outputs/closing-worksheet.csv")

# Compare annual amounts before any monthly rounding.
sales <- sf::st_drop_geometry(readRDS("data/processed/sales_with_tracts.rds"))
comparison <- compare_property_taxes(sales, durham_rates_2026)
readr::write_csv(comparison$checks, "data/processed/property_tax_checks_2026.csv")
readr::write_csv(comparison$summary, "outputs/property-tax-summary.csv")

# Check whether rounding each levy separately explains the largest differences.
review <- comparison$largest
units <- review$assessment / 100
review$county_operating <- round(units * 0.5035, 2)
review$capital_finance <- round(units * 0.0757, 2)
review$city <- round(units * 0.4371, 2)
review$bid <- ifelse(review$district == "CAPITAL FINANCE,DURHAM-BID", round(units * 0.07, 2), 0)
review$component_total <- with(review, round(county_operating + capital_finance + city + bid, 2))
review$component_difference <- round(review$component_total - review$annual_bill, 2)
readr::write_csv(review, "outputs/property-tax-review.csv")

results <- compare_purchases(sales, households, costs, rules)

# Keep a single row per sale and household, including homes with incomplete taxes.
stopifnot(nrow(results) == nrow(sales) * nrow(households),
          !anyDuplicated(results[c("household", "sale_id")]))
saveRDS(results, "data/processed/purchase_scenarios.rds")
readr::write_csv(results, "data/processed/purchase_scenarios.csv")
counts <- dplyr::count(results, household, outcome, name = "sales")
readr::write_csv(counts, "outputs/purchase-outcomes.csv")
