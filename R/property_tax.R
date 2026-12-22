# Combined 2026 dollars per $100 for properties fully inside Durham.
durham_rates_2026 <- c("CAPITAL FINANCE" = 1.0163, "CAPITAL FINANCE,DURHAM-BID" = 1.0863)

adjusted_tax <- function(monthly_tax, increase) {
  round(monthly_tax * (1 + increase), 2)
}

property_tax <- function(assessment, rate_per_100) {
  annual_tax <- round(assessment * rate_per_100 / 100, 2)
  data.frame(annual_tax, monthly_tax = round(annual_tax / 12, 2), row.names = NULL)
}

parcel_tax_2026 <- function(parcels) {
  # Split parcels pay the city and fire district rates on their respective shares.
  fire_rates <- c("NEW-HOPE-FD" = 0.6583, "LEBANON-FD" = 0.6711,
                  "DCFR-SD" = 0.6621, "REDWOOD-FD" = 0.6724)
  city_share <- as.numeric(parcels$CITY_PCNT) / 100
  fire_share <- as.numeric(parcels$FIRE_PCNT) / 100
  rate <- durham_rates_2026[parcels$SPEC_DIST] * city_share +
    ifelse(city_share == 1, 0, fire_rates[parcels$FIRE_DISTRICT] * fire_share)
  value <- parcels$TOTAL_PROP_VALUE
  value[value <= 0] <- NA_real_
  property_tax(value, unname(rate))$annual_tax
}

sale_tax_2026 <- function(sales, deeds, assessments) {
  annual <- parcel_tax_2026(sales)

  # Include the vacant lots on each combined deed without counting the house twice.
  houses <- subset(sales, shared_deed, select = c(sale_id, sale_book, sale_page, REID))
  lots <- dplyr::inner_join(houses, deeds, by = c("sale_book" = "DEED_BOOK", "sale_page" = "DEED_PAGE"),
                            suffix = c("_home", ""))
  lots <- lots[lots$REID != lots$REID_home, c("sale_id", "REID")]
  lots <- dplyr::left_join(lots, assessments, by = "REID", na_matches = "never",
                           relationship = "many-to-one")
  lots$tax <- parcel_tax_2026(lots)
  extras <- dplyr::summarise(lots, extra_tax = sum(tax), .by = sale_id)
  i <- which(sales$shared_deed)
  annual[i] <- annual[i] + extras$extra_tax[match(sales$sale_id[i], extras$sale_id)]
  round(annual / 12, 2)
}

compare_property_taxes <- function(sales, rates) {
  # Use the original annual bill only for comparison, never as a second charge.
  bills <- sales[sales$bill_status == "comparable", ]
  rate <- unname(rates[bills$SPEC_DIST])
  estimate <- property_tax(bills$TOTAL_PROP_VALUE, rate)
  difference <- round(estimate$annual_tax - bills$bill_amount, 2)
  checks <- data.frame(
    sale_id = bills$sale_id, REID = bills$REID, district = bills$SPEC_DIST,
    assessment = bills$TOTAL_PROP_VALUE, rate_per_100 = rate, estimate,
    annual_bill = bills$bill_amount, difference, absolute_difference = abs(difference)
  )
  checks <- checks[order(-checks$absolute_difference, checks$REID), ]
  summary <- data.frame(
    status = if (nrow(checks)) "available" else "unavailable",
    comparable_bills = nrow(checks),
    median_absolute_difference_usd_per_year = median(checks$absolute_difference)
  )
  list(checks = checks, summary = summary, largest = head(checks, 5))
}
