source("R/affordability.R")
source("R/mortgage.R")
source("R/billing.R")
source("R/property_tax.R")
source("R/scenarios.R")
source("R/summary.R")

dir.create("outputs/sample", recursive = TRUE, showWarnings = FALSE)
rules <- readr::read_csv("config/rules.csv", show_col_types = FALSE)
costs <- readr::read_csv("config/costs.csv", show_col_types = FALSE)
households <- readr::read_csv("config/scenarios.csv", show_col_types = FALSE)

# Run the usual bill checks. The third fictional home deliberately has no bill.
types <- readr::cols(PIN_EXT = "c", CITY_PCNT = "c", FIRE_PCNT = "c", SPEC_DIST_PCNT = "c")
sales <- readr::read_csv("data/sample/sales.csv", col_types = types)
bills <- readr::read_csv("data/sample/billing.csv", col_types = types)
study <- study_bills(sales, prepare_billing(bills, 2026))
sales$shared_deed <- FALSE
sales <- attach_bills(sales, study$lookup, study$review)
sales$monthly_tax <- round(parcel_tax_2026(sales) / 12, 2)
comparison <- compare_property_taxes(sales, durham_rates_2026)
readr::write_csv(comparison$checks, "outputs/sample/property-tax-checks.csv")

# Use a simple diagram of fictional tracts so the dashboard works offline.
box <- sf::st_bbox(c(xmin = 0, ymin = 0, xmax = 3, ymax = 1), crs = 4326)
grid <- sf::st_make_grid(sf::st_as_sfc(box), n = c(3, 1))
tracts <- sf::st_sf(GEOID = sales$GEOID, tract = sales$GEOID, geometry = grid)
saveRDS(list(sales = sales, tracts = tracts), "outputs/sample/dashboard.rds")

pairs <- compare_purchases(sales, households, costs, rules)
pairs$bill_status <- sales$bill_status[match(pairs$sale_id, sales$sale_id)]
city <- affordability_summary(pairs)
readr::write_csv(pairs, "outputs/sample/purchases.csv")
readr::write_csv(city, "outputs/sample/affordability.csv")
message("Fictional demo rebuilt in outputs/sample/")
