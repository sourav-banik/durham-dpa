source("R/summary.R")

pairs <- readRDS("data/processed/purchase_scenarios.rds")
tracts <- readRDS("data/processed/tracts_2026.rds")
sales <- sf::st_drop_geometry(readRDS("data/processed/sales_with_tracts.rds"))
pairs <- dplyr::left_join(pairs, sales[c("sale_id", "bill_status")], by = "sale_id",
                          relationship = "many-to-one")

# Calculate city shares directly from all pairs, giving each sale equal weight.
city <- affordability_summary(pairs)
by_tract <- affordability_summary(pairs, tracts$GEOID)
totals <- dplyr::summarise(by_tract, dplyr::across(retained_sales:additional_homes, sum),
                           .by = household)
stopifnot(identical(totals, city[names(totals)]))

# Count each sale once across the three households.
bills <- dplyr::distinct(pairs, sale_id, bill_status, missing_tax)
coverage <- dplyr::summarise(bills, .by = bill_status, retained_sales = dplyr::n(),
                             usable_sales = sum(!missing_tax), missing_tax_sales = sum(missing_tax))
stopifnot(sum(coverage$retained_sales) == nrow(sales), !anyNA(bills$bill_status))

readr::write_csv(city, "outputs/affordability-city.csv", na = "")
readr::write_csv(by_tract, "outputs/affordability-tracts.csv", na = "")
readr::write_csv(coverage, "outputs/city-bill-coverage.csv")
tax <- data.frame(tax_year = 2026, retained = nrow(sales), estimated = city$usable_sales[1],
                  comparable = city$comparable_bills[1])
tax$bill_coverage_pct <- round(100 * tax$comparable / tax$retained, 2)
tax$method <- if (tax$comparable > 0) {
  "Assessment estimates checked against bills"
} else {
  "Assessment-based estimates only"
}
readr::write_csv(tax, "outputs/tax-coverage.csv")
message(sprintf("%d taxes: %s. Estimates for %d of %d sales. Comparable bills: %d (%.2f%%).",
                tax$tax_year, tax$method, tax$estimated, tax$retained,
                tax$comparable, tax$bill_coverage_pct))
