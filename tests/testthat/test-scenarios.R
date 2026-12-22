test_that("each household and sale has one outcome and independent purchase checks", {
  sales <- data.frame(sale_id = 1:100, GEOID = "37063000100", monthly_tax = 200,
                      sale_price = seq(150000, by = 5000, length.out = 100))
  pairs <- compare_purchases(sales, households, costs, rules)
  expect_equal(nrow(pairs), 300)
  expect_false(anyDuplicated(pairs[c("household", "sale_id")]) > 0)
  expect_setequal(pairs$outcome, c("affordable without help", "affordable only with help",
                                   "still out of reach"))
  blocked <- subset(pairs, outcome == "still out of reach")
  failed <- with(blocked, price_above_ceiling | assisted_down_payment_short |
                   assisted_fees_short | assisted_over_housing_limit | assisted_over_debt_limit)
  expect_true(all(failed))
})

test_that("income eligibility and bill matching do not control the unassisted payment", {
  buyer <- households[1, ]
  buyer$annual_income <- 100000
  sales <- data.frame(sale_id = 1:3, GEOID = "37063000100", sale_price = 150000,
                      bill_status = c("comparable", "unmatched", "unmatched"),
                      monthly_tax = c(150, 150, NA))
  pairs <- compare_purchases(sales, buyer, costs, rules)
  expect_true(all(pairs$income_above_limit & pairs$award == 0))
  expect_equal(pairs$outcome[1:2], rep("affordable without help", 2))
  expect_equal(pairs$unassisted_monthly_payment[1], pairs$unassisted_monthly_payment[2])
  expect_equal(pairs$assisted_monthly_payment[1], pairs$assisted_monthly_payment[2])
  expect_true(pairs$missing_tax[3] && is.na(pairs$unassisted_monthly_payment[3]) &&
                is.na(pairs$assisted_monthly_payment[3]))
})
