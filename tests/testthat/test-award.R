test_that("the award is capped through the price ceiling", {
  prices <- c(300000, 320000, 400000, 400001)
  result <- maximum_award(prices, 72000, 3, 16000, rules)

  expect_equal(result$award, c(75000, 80000, 80000, 0))
  expect_match(result$reason[4], "Price")
  expect_true(all(result$unassisted_option))
})

test_that("income above the limit blocks assistance even with enough buyer cash", {
  result <- maximum_award(300000, 91551, 3, 1000, rules)

  expect_true(result$contribution_ok)
  expect_equal(result$award, 0)
  expect_match(result$reason, "Income")
})

test_that("the minimum buyer contribution is inclusive", {
  result <- maximum_award(300000, 72000, 3, c(999, 1000), rules)

  expect_equal(result$contribution_ok, c(FALSE, TRUE))
  expect_equal(result$award, c(0, 75000))
  expect_match(result$reason[1], "Buyer cash")
})
