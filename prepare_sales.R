source("R/fetch.R")
source("R/clean.R")
source("R/billing.R")
source("R/property_tax.R")

# Fetch both extracts together when the parcel snapshot is missing.
new_parcels <- !all(file.exists(c("data/raw/parcels_study.rds", "data/raw/parcel_query.csv")))
if (new_parcels) download_study_parcels()
if (new_parcels || !file.exists("data/raw/deed_index.rds")) download_deed_index()

# Freeze the sale count and IDs before looking at any bills.
parcels <- readRDS("data/raw/parcels_study.rds")
deeds <- readRDS("data/raw/deed_index.rds")
clean <- clean_sales(parcels, deeds, read_sale_reviews())
sales <- clean$sales
rules <- readr::read_csv("config/rules.csv", show_col_types = FALSE)
ceiling_price <- rules$value[rules$rule == "price_ceiling"]
before <- data.frame(downloaded = nrow(parcels), retained = nrow(sales),
                     above_ceiling = sum(sales$sale_price > ceiling_price))
readr::write_csv(before, "outputs/sales-before-billing.csv")
readr::write_csv(clean$audit, "data/processed/sale_audit.csv")
reasons <- dplyr::count(clean$audit, decision, reason, name = "records")
readr::write_csv(reasons, "outputs/sale-decisions.csv")

# Keep sales without comparable bills in the coverage denominator.
if (isTRUE(getOption("durham.skip_bills"))) {
  joined <- sales
  joined$bill_status <- "unresolved"
  joined$bill_reason <- "Bulk billing match unavailable"
  joined$bill_amount <- NA_real_
  joined$monthly_tax <- round(parcel_tax_2026(sales) / 12, 2)
  joined$monthly_tax[sales$shared_deed] <- NA_real_
} else {
  if (!file.exists(billing_path)) download_billing()
  billing <- read_billing()
  prepared <- prepare_billing(billing, 2026)
  study <- study_bills(parcels, prepared)
  joined <- attach_bills(sales, study$lookup, study$review)
  readr::write_csv(prepared$keys, "outputs/billing-keys-2026.csv")
  readr::write_csv(study$review, "data/processed/study_bill_review_2026.csv")

  # Only shared deeds need assessments of companion lots from the county file.
  joined$monthly_tax <- sale_tax_2026(sf::st_drop_geometry(sales), deeds, subset(billing, YEAR == 2026))
}
saveRDS(joined, "data/processed/sales.rds")
coverage <- dplyr::count(sf::st_drop_geometry(joined), bill_status, name = "sales")
coverage$share <- coverage$sales / nrow(sales)
readr::write_csv(coverage, "outputs/bill-coverage.csv")
