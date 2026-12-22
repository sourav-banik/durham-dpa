test_that("the original mortgage comparison matches the proposal", {
  months <- c(3, 5, 10, 15) * 12
  result <- compare_mortgages(304000, 224000, 80000, 0.065, months, rules)

  expect_equal(round(result$monthly_savings[1], 2), 505.65)
  expect_equal(round(result$city_balance), c(64000, 53333, 26667, 0))
  expect_equal(round(result$benefit), c(31337, 51895, 101833, 149065))
})

test_that("Durham forgives one installment per completed year", {
  balances <- city_balance(80000, c(11, 12, 180, 192), rules)
  expect_equal(balances, c(80000, 80000 * 14 / 15, 0, 0))
})
