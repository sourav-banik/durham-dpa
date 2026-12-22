test_that("assistance adds 15 percentage points and empty tracts have no rate", {
  pairs <- data.frame(
    household = "A", GEOID = "001", bill_status = "comparable", missing_tax = FALSE,
    unassisted_affordable = 1:100 <= 20, assisted_affordable = 1:100 %in% 21:35
  )
  city <- affordability_summary(pairs)
  tracts <- affordability_summary(pairs, c("001", "002"))

  expect_equal(c(city$pct_without, city$pct_with_option, city$gain_pp), c(20, 35, 15))
  expect_equal(tracts$status[2], "No data")
  expect_true(is.na(tracts$gain_pp[2]))
})
