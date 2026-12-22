affordability_summary <- function(pairs, tract_ids = NULL) {
  if (is.null(tract_ids)) {
    groups <- dplyr::group_by(pairs, household)
  } else {
    # Keep all mapped tracts, including those with no sales.
    pairs$GEOID <- factor(pairs$GEOID, levels = sort(tract_ids))
    groups <- dplyr::group_by(pairs, household, GEOID, .drop = FALSE)
  }

  # A buyer can still choose the unassisted purchase when assistance is available.
  counts <- dplyr::summarise(
    groups,
    retained_sales = dplyr::n(),
    comparable_bills = sum(bill_status == "comparable"),
    missing_tax_sales = sum(missing_tax),
    usable_sales = retained_sales - missing_tax_sales,
    affordable_without = sum(!missing_tax & unassisted_affordable),
    affordable_with_option = sum(!missing_tax & (unassisted_affordable | assisted_affordable)),
    .groups = "drop"
  )
  if (!is.null(tract_ids)) counts$GEOID <- as.character(counts$GEOID)

  # Use the same denominator for both shares and round only after subtraction.
  denominator <- counts$usable_sales
  denominator[denominator == 0] <- NA_integer_
  before <- counts$affordable_without / denominator
  after <- counts$affordable_with_option / denominator
  counts$additional_homes <- counts$affordable_with_option - counts$affordable_without
  counts$pct_without <- round(100 * before, 2)
  counts$pct_with_option <- round(100 * after, 2)
  counts$gain_pp <- round(100 * (after - before), 2)
  counts$status <- ifelse(is.na(denominator), "No data", "Available")
  counts
}
