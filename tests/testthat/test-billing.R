test_that("a repeated bill cannot double a property's tax", {
  bills <- data.frame(
    YEAR = c(2026, 2026, 2026, 2025), REID = c("001", "001", "002", "002"),
    PIN = c("010", "010", "020", "020"), PIN_EXT = "000",
    CITY = "DURHAM", CITY_PCNT = "100", FIRE_PCNT = NA, SPEC_DIST = "CAPITAL FINANCE",
    SPEC_DIST_PCNT = "100", IS_PENDING = "N", OTHER_EXMPT = 0, TOTAL_DEFERRED_VALUE = 0,
    TOTAL_PROP_VALUE = 100000, ORIGINAL_BILL_AMOUNT = 1016.30
  )

  result <- prepare_billing(bills, 2026)
  expect_equal(result$review$REID, c("001", "001"))
  expect_equal(result$review$reason, rep("Repeated REID", 2))
  expect_equal(result$lookup$REID, "002")
  expect_equal(result$lookup$ORIGINAL_BILL_AMOUNT, 1016.30)
})
