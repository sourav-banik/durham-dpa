allocation_options <- function(profiles, prices, costs, rules) {
  offers <- dplyr::cross_join(profiles, data.frame(price = prices))
  tax <- property_tax(offers$price, durham_rates_2026[["CAPITAL FINANCE"]])$monthly_tax
  budget <- monthly_budget(offers$annual_income, offers$monthly_debt, rules)$budget
  cap <- with(offers, maximum_award(price, annual_income, household_size, available_cash, rules)$award)
  fits <- function(amount) {
    loan <- closing_worksheet(offers$price, offers$available_cash, amount, tax, costs, rules)
    loan$cash_ok & loan$monthly_payment <= budget
  }

  # Search whole dollars with the same closing and mortgage insurance tests as the main model.
  possible <- !fits(0) & fits(cap)
  low <- rep(0, nrow(offers))
  high <- floor(cap)
  while (any(high - low > 1)) {
    mid <- floor((low + high) / 2)
    ok <- fits(mid)
    high[ok] <- mid[ok]
    low[!ok] <- mid[!ok]
  }
  stopifnot(all(fits(high)[possible]), !any(fits(high - 1)[possible]))
  data.frame(offers[possible, ], formula = cap[possible], minimum = high[possible])
}

allocate_homes <- function(offers, plan, budget, buyers_per_group, homes_per_price) {
  # Each variable counts identical buyers at one price. Limit both sides of the match.
  buyers <- t(model.matrix(~ 0 + factor(household), offers))
  homes <- t(model.matrix(~ 0 + factor(price), offers))
  amount <- offers[[plan]]
  constraints <- rbind(buyers, homes, amount)
  limits <- c(rep(buyers_per_group, nrow(buyers)), rep(homes_per_price, nrow(homes)), budget)
  signs <- rep("<=", length(limits))
  solve_plan <- function(direction, objective) {
    fit <- lpSolve::lp(direction, objective, constraints, signs, limits, all.int = TRUE)
    stopifnot(fit$status == 0)
    round(fit$solution)
  }

  # Maximize purchases, then minimize spending. Favor lower incomes for equal costs.
  served <- sum(solve_plan("max", rep(1, nrow(offers))))
  constraints <- rbind(constraints, 1)
  signs <- c(signs, "=")
  limits <- c(limits, served)
  rank <- match(offers$annual_income, sort(unique(offers$annual_income)))
  counts <- solve_plan("min", amount + rank / (served * max(rank) + 1))
  assigned <- offers[rep(seq_len(nrow(offers)), counts), ]
  make_id <- function(group) {
    paste(group, ave(seq_len(served), group, FUN = seq_along), sep = "-")
  }
  assigned$buyer_id <- make_id(assigned$household)
  assigned$home_id <- make_id(assigned$price)
  assigned$plan <- plan
  assigned$award <- assigned[[plan]]
  stopifnot(!anyDuplicated(assigned$buyer_id), !anyDuplicated(assigned$home_id),
            sum(assigned$award) <= budget, max(table(assigned$price)) <= homes_per_price,
            max(table(assigned$household)) <= buyers_per_group)
  assigned
}
