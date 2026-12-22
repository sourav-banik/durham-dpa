test_that("household B's budget uses the lower monthly limit", {
  result <- monthly_budget(buyer$annual_income, buyer$monthly_debt, rules)
  expect_equal(result$monthly_income, 6000)
  expect_equal(result$housing_limit, 2100)
  expect_equal(result$debt_based_limit, 2400)
  expect_equal(result$budget, 2100)
  expect_equal(monthly_budget(buyer$annual_income, 900, rules)$budget, 1800)
})
