test_that("a payment at the budget still fits when only property tax rises", {
  # Set the non-tax portion of the assisted payment to $1,890.
  principal_interest <- round(mortgage_payment(233600, 0.065, 30), 2)
  costs$value[costs$assumption == "homeowners_insurance"] <- 1890 - principal_interest
  sales <- data.frame(sale_id = 1:3, GEOID = "001", sale_price = 320000,
                      monthly_tax = adjusted_tax(200, c(0, 0.05, 0.10)))
  pairs <- compare_purchases(sales, buyer, costs, rules)
  expect_equal(pairs$assisted_monthly_payment, c(2090, 2100, 2110))
  expect_equal(pairs$assisted_affordable, c(TRUE, TRUE, FALSE))
})

test_that("changing the cap and ceiling starts from the original award rules", {
  sales <- data.frame(sale_id = 1:3, GEOID = "001", sale_price = c(200000, 320000, 450000),
                      monthly_tax = 200)
  cap <- data.frame(run = "cap", setting = "award_cap", value = 60000)
  ceiling <- data.frame(run = "ceiling", setting = "price_ceiling", value = 450000)
  expect_equal(run_alternative(cap, sales, buyer, costs, rules)$pairs$award, c(50000, 60000, 0))
  expect_equal(run_alternative(ceiling, sales, buyer, costs, rules)$pairs$award, c(50000, 80000, 80000))
})
