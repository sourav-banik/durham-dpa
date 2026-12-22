test_that("the income limit is inclusive and missing sizes stay unknown", {
  expect_true(meets_income_limit(91550, 3, rules))
  expect_false(meets_income_limit(91551, 3, rules))
  expect_warning(result <- meets_income_limit(91550, NA, rules), "Household size")
  expect_true(is.na(result))
})
