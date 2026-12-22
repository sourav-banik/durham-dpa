moving_wealth <- function(loan, scenario, costs, rules, years = c(3, 5, 10, 15)) {
  months <- 12 * years
  month <- seq_len(max(months))
  completed <- (month - 1) %/% 12
  rent <- scenario$monthly_rent * (1 + scenario$rent_growth)^completed
  value <- loan$price * (1 + scenario$home_growth)^completed
  upkeep <- value * scenario$maintenance / 12
  own <- loan$monthly_payment + upkeep

  # Give both paths the same funds each month. Invest the cheaper path's savings at month end.
  growth <- (1 + scenario$investment_return)^(month / 12)
  invested <- function(initial, deposits) {
    (growth * (initial + cumsum(deposits / growth)))[months]
  }
  renter_fund <- invested(loan$buyer_cash, pmax(own - rent, 0))
  owner_fund <- invested(0, pmax(rent - own, 0))

  # Pay selling costs and both loans once, then discount the two terminal balances.
  proceeds <- loan$price * (1 + scenario$home_growth)^years
  fees <- proceeds * scenario$selling_cost
  rate <- costs$value[costs$assumption == "mortgage_rate"]
  term <- rules$value[rules$rule == "fixed_mortgage_term"]
  mortgage <- mortgage_balance(loan$first_mortgage, rate, term, months)
  due <- city_balance(loan$assistance, months, rules)
  equity <- proceeds - fees - mortgage - due
  discount <- (1 + scenario$discount_rate)^years
  rent_today <- renter_fund / discount
  buy_today <- (equity + owner_fund) / discount
  gap <- buy_today - rent_today
  data.frame(scenario = scenario$scenario, years, rent_at_move = rent[months],
             monthly_upkeep = upkeep[months], proceeds, fees, mortgage, due, equity,
             owner_fund, renter_fund, rent_today, buy_today, gap,
             higher = ifelse(gap > 0, "Buying", ifelse(gap < 0, "Renting", "Tie")))
}
