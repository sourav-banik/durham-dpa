# Present value of $1 paid each month for the remaining term.
annuity_factor <- function(annual_rate, months) {
  rate <- annual_rate / 12
  if (rate == 0) return(months)

  (1 - (1 + rate)^(-months)) / rate
}

mortgage_payment <- function(principal, annual_rate, term_years) {
  principal / annuity_factor(annual_rate, term_years * 12)
}

mortgage_balance <- function(principal, annual_rate, term_years, payments_made) {
  payment <- mortgage_payment(principal, annual_rate, term_years)
  remaining <- pmax(term_years * 12 - payments_made, 0)
  payment * annuity_factor(annual_rate, remaining)
}

city_balance <- function(award, months, rules) {
  years <- rules$value[rules$rule == "forgiveness_period"]
  completed_years <- months %/% 12
  award * pmax(years - completed_years, 0) / years
}

compare_mortgages <- function(unassisted_loan, assisted_loan, award, annual_rate,
                              months, rules) {
  term <- rules$value[rules$rule == "fixed_mortgage_term"]
  payments <- pmin(months, term * 12)
  monthly_savings <- mortgage_payment(unassisted_loan, annual_rate, term) -
    mortgage_payment(assisted_loan, annual_rate, term)

  # At move-out, account for both mortgage balances and the amount owed to Durham.
  unassisted_balance <- mortgage_balance(unassisted_loan, annual_rate, term, payments)
  assisted_balance <- mortgage_balance(assisted_loan, annual_rate, term, payments)
  city_due <- city_balance(award, months, rules)
  benefit <- monthly_savings * payments + unassisted_balance - assisted_balance - city_due

  data.frame(months, monthly_savings, unassisted_balance, assisted_balance,
             city_balance = city_due, benefit)
}
