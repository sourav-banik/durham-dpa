test_that("closing costs reduce cash for the price and monthly tax is counted once", {
  tax <- property_tax(320000, 1.0163)
  result <- closing_worksheet(320000, 16000, c(80000, 0), tax$monthly_tax, costs, rules)

  expect_equal(result$closing_costs[1], 9600)
  expect_equal(result$cash_for_price[1], 6400)
  expect_equal(result$first_mortgage, c(233600, 313600))
  expect_equal(result$down_payment_shortfall, c(0, 9600))
  expect_equal(result$cash_ok, c(TRUE, FALSE))
  expect_equal(tax$monthly_tax, 271.01)
  expect_equal(result$monthly_payment, result$principal_interest + 271.01 + 150 + c(0, 130.67))
})
