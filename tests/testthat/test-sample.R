test_that("the three fictional sale prices match the sample", {
  path <- test_path("..", "..", "data", "sample", "sales.csv")
  sales <- readr::read_csv(path, show_col_types = FALSE)

  expect_equal(sales$sale_price, c(245000, 320000, 425000))
})
