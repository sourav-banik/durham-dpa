meets_income_limit <- function(annual_income, household_size = NA, rules) {
  limits <- rules[rules$rule == "income_limit", ]
  limit <- limits$value[match(household_size, limits$household_size)]

  if (anyNA(limit)) {
    warning("Household size is missing or has no published income limit.")
  }

  annual_income <= limit
}

maximum_award <- function(price, annual_income, household_size, available_cash, rules) {
  price_ok <- price <= rules$value[rules$rule == "price_ceiling"]
  income_ok <- meets_income_limit(annual_income, household_size, rules)
  contribution_ok <- available_cash >= rules$value[rules$rule == "minimum_buyer_contribution"]

  rate <- rules$value[rules$rule == "award_rate"]
  cap <- rules$value[rules$rule == "award_cap"]
  award <- ifelse(price_ok & income_ok & contribution_ok, pmin(price * rate, cap), 0)

  # Keep every reason when more than one check fails.
  income_reason <- ifelse(income_ok, "", "Income exceeds the limit. ")
  income_reason[is.na(income_ok)] <- "Income check incomplete. "
  reason <- trimws(paste0(
    ifelse(price_ok, "", "Price exceeds the ceiling. "),
    income_reason,
    ifelse(contribution_ok, "", "Buyer cash is below the minimum contribution.")
  ))

  # The unassisted purchase still needs its own affordability check.
  data.frame(award, price_ok, income_ok, contribution_ok, reason, unassisted_option = TRUE)
}

monthly_budget <- function(annual_income, monthly_debt, rules) {
  housing_ratio <- rules$value[rules$rule == "standard_housing_ratio"]
  debt_ratio <- rules$value[rules$rule == "total_debt_ratio"]

  # Other debt reduces the amount left for housing under the total debt limit.
  monthly_income <- annual_income / 12
  housing_limit <- monthly_income * housing_ratio
  debt_based_limit <- monthly_income * debt_ratio - monthly_debt

  data.frame(
    monthly_income,
    housing_limit,
    debt_based_limit,
    budget = pmin(housing_limit, debt_based_limit)
  )
}

closing_worksheet <- function(price, buyer_cash, assistance, monthly_tax, costs, rules) {
  cost <- setNames(costs$value, costs$assumption)
  term <- rules$value[rules$rule == "fixed_mortgage_term"]

  # Pay fees from buyer cash first, then apply remaining funds to the price.
  closing_costs <- round(price * cost[["closing_cost_rate"]], 2)
  cash_for_fees <- pmin(buyer_cash, closing_costs)
  assistance_for_fees <- pmin(assistance, closing_costs - cash_for_fees)
  unpaid_fees <- closing_costs - cash_for_fees - assistance_for_fees
  cash_for_price <- pmin(price, buyer_cash - cash_for_fees)
  assistance_for_price <- pmin(price - cash_for_price, assistance - assistance_for_fees)
  down_payment <- cash_for_price + assistance_for_price
  first_mortgage <- price - down_payment
  minimum_down <- round(price * cost[["minimum_down_payment_rate"]], 2)
  down_payment_shortfall <- pmax(minimum_down - down_payment, 0)
  cash_ok <- unpaid_fees == 0 & down_payment_shortfall == 0

  # Show the hypothetical payment even when the buyer is short of cash.
  principal_interest <- round(mortgage_payment(first_mortgage, cost[["mortgage_rate"]], term), 2)
  mortgage_insurance <- ifelse(
    first_mortgage > price * cost[["mortgage_insurance_ltv_threshold"]],
    round(first_mortgage * cost[["mortgage_insurance_rate"]] / 12, 2), 0
  )
  homeowners_insurance <- cost[["homeowners_insurance"]]
  dues <- cost[["association_dues"]]
  extra_monthly_cost <- cost[["extra_monthly_cost"]]
  monthly_payment <- round(principal_interest + monthly_tax + homeowners_insurance +
                             mortgage_insurance + dues + extra_monthly_cost, 2)

  data.frame(price, buyer_cash, closing_costs, cash_for_fees, cash_for_price, assistance,
             assistance_for_fees, assistance_for_price, unpaid_fees, first_mortgage,
             minimum_down, down_payment_shortfall, cash_ok, principal_interest,
             monthly_tax, homeowners_insurance, mortgage_insurance, dues, extra_monthly_cost,
             monthly_payment)
}
