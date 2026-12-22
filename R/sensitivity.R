run_alternative <- function(option, sales, households, costs, rules) {
  # Each call changes a local copy of the original settings.
  setting <- option$setting
  tax_increase <- 0
  if (setting == "tax_increase") {
    tax_increase <- option$value
    sales$monthly_tax <- adjusted_tax(sales$monthly_tax, tax_increase)
  } else if (setting %in% names(households)) {
    households[[setting]] <- option$value
  } else if (setting %in% costs$assumption) {
    costs$value[costs$assumption == setting] <- option$value
  } else {
    rules$value[match(setting, rules$rule)] <- option$value
  }
  current <- compare_purchases(sales, households, costs, rules)

  # Save the effective values alongside the counts for each household.
  profiles <- dplyr::distinct(current, household, household_size, annual_income, available_cash,
                              monthly_debt, budget, income_above_limit)
  settings <- data.frame(option, profiles, tax_increase,
                         mortgage_rate = costs$value[costs$assumption == "mortgage_rate"],
                         extra_monthly_cost = costs$value[costs$assumption == "extra_monthly_cost"],
                         award_cap = rules$value[rules$rule == "award_cap"],
                         price_ceiling = rules$value[rules$rule == "price_ceiling"])
  list(settings = settings, pairs = current)
}

compare_to_baseline <- function(run, current, baseline) {
  # Compare the same household and sale in every row.
  stopifnot(identical(current$sale_id, baseline$sale_id),
            identical(current$household, baseline$household))
  above_budget <- function(x) {
    !x$missing_tax & x$unassisted_budget_left < 0 & x$assisted_budget_left < 0
  }
  before <- can_buy(baseline)
  after <- can_buy(current)
  data.frame(
    run,
    current[c("household", "sale_id", "GEOID", "income_above_limit", "award", "monthly_tax",
              "budget", "unassisted_monthly_payment", "assisted_monthly_payment", "missing_tax")],
    baseline_outcome = baseline$outcome, outcome = current$outcome,
    baseline_affordable = before, affordable = after,
    lost = before & !after, gained = !before & after,
    above_budget = above_budget(current),
    remained_above_budget = above_budget(baseline) & above_budget(current)
  )
}

summarize_changes <- function(changes, tract_ids = NULL) {
  if (is.null(tract_ids)) {
    groups <- dplyr::group_by(changes, run, household)
  } else {
    changes$GEOID <- factor(changes$GEOID, levels = sort(tract_ids))
    groups <- dplyr::group_by(changes, run, household, GEOID, .drop = FALSE)
  }
  counts <- dplyr::summarise(
    groups, usable_sales = sum(!missing_tax), missing_tax_sales = sum(missing_tax),
    affordable_baseline = sum(baseline_affordable), affordable_now = sum(affordable),
    without_help = sum(outcome == "affordable without help"),
    only_with_help = sum(outcome == "affordable only with help"),
    out_of_reach = sum(outcome == "still out of reach"),
    lost_homes = sum(lost), gained_homes = sum(gained),
    changed_category = sum(baseline_outcome != outcome),
    above_budget_now = sum(above_budget), still_above_budget = sum(remained_above_budget),
    .groups = "drop"
  )
  # Newly affordable homes do not offset losses from the original set.
  counts$pct_lost <- ifelse(counts$affordable_baseline > 0,
                            round(100 * counts$lost_homes / counts$affordable_baseline, 2), NA_real_)
  counts$sales_status <- ifelse(counts$usable_sales == 0, "No data", "Available")
  counts
}
