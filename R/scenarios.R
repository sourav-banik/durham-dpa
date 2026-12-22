can_buy <- function(pairs) {
  !pairs$missing_tax & (pairs$unassisted_affordable | pairs$assisted_affordable)
}

purchase_costs <- function(pairs, limits, assistance, costs, rules) {
  loan <- closing_worksheet(pairs$sale_price, pairs$available_cash, assistance,
                            pairs$monthly_tax, costs, rules)
  minimum <- rules$value[rules$rule == "minimum_buyer_contribution"]
  required <- pmax(loan$closing_costs + loan$minimum_down - assistance,
                   ifelse(assistance > 0, minimum, 0))

  # Keep each failed cash and income ratio check, even if another one already fails.
  data.frame(
    cash_required = round(required, 2),
    cash_used = loan$cash_for_fees + loan$cash_for_price,
    cash_shortfall = round(loan$unpaid_fees + loan$down_payment_shortfall, 2),
    fees_short = loan$unpaid_fees > 0,
    down_payment_short = loan$down_payment_shortfall > 0,
    first_mortgage = loan$first_mortgage,
    monthly_payment = loan$monthly_payment,
    budget_left = round(limits$budget - loan$monthly_payment, 2),
    over_housing_limit = loan$monthly_payment > limits$housing_limit,
    over_debt_limit = loan$monthly_payment > limits$debt_based_limit,
    affordable = loan$cash_ok & loan$monthly_payment <= limits$budget
  )
}

compare_purchases <- function(sales, households, costs, rules) {
  # One tax estimate per sale feeds both options for every household.
  pairs <- dplyr::cross_join(households, sales[c("sale_id", "GEOID", "sale_price", "monthly_tax")])
  limits <- monthly_budget(pairs$annual_income, pairs$monthly_debt, rules)
  aid <- maximum_award(pairs$sale_price, pairs$annual_income, pairs$household_size,
                       pairs$available_cash, rules)
  without <- purchase_costs(pairs, limits, 0, costs, rules)
  assisted <- purchase_costs(pairs, limits, aid$award, costs, rules)
  assisted$affordable <- aid$award > 0 & assisted$affordable

  # Missing tax is a data gap. A purchase that works without aid takes priority.
  missing_tax <- is.na(pairs$monthly_tax)
  outcome <- dplyr::case_when(
    missing_tax ~ "tax estimate unavailable",
    without$affordable ~ "affordable without help",
    assisted$affordable ~ "affordable only with help",
    .default = "still out of reach"
  )
  names(without) <- paste0("unassisted_", names(without))
  names(assisted) <- paste0("assisted_", names(assisted))
  data.frame(pairs, limits, outcome, missing_tax, award = aid$award,
             price_above_ceiling = !aid$price_ok, income_above_limit = !aid$income_ok,
             contribution_short = !aid$contribution_ok, without, assisted)
}
