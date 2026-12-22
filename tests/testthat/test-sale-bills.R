test_that("missing and ambiguous bills leave one row per sale", {
  sales <- data.frame(sale_id = 1:4, REID = c("001", "002", NA, "004"), shared_deed = FALSE)
  bills <- data.frame(REID = c("002", "002", NA, "004"),
                      ORIGINAL_BILL_AMOUNT = c(2100, 2300, 3100, 4200))

  result <- attach_bills(sales, bills)
  expect_identical(result$sale_id, sales$sale_id)
  expect_equal(result$bill_status, c("unmatched", "unresolved", "unresolved", "comparable"))
  expect_equal(result$bill_amount, c(NA, NA, NA, 4200))
})
