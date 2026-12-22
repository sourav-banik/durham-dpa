read_sale_reviews <- function() {
  read_review <- function(path) {
    readr::read_csv(path, col_types = readr::cols_only(
      REID = "c", sale_date = "D", price_usd = "d", sale_book = "c",
      sale_page = "c", sale_decision = "c", sale_note = "c"
    ))
  }
  dplyr::bind_rows(read_review("docs/sale-review.csv"), read_review("docs/transfer-review.csv"))
}

# Count all lots before removing vacant land or excluded property types.
summarize_deeds <- function(parcels, deeds) {
  i <- match(deeds$REID, parcels$REID)
  package <- parcels$PKG_SALE_DATE[i] == deeds$DEED_DATE & parcels$PKG_SALE_PRICE[i] > 0
  land <- deeds$LAND_SALE_DATE == deeds$DEED_DATE
  deeds$allocation <- dplyr::case_when(
    package ~ parcels$PKG_SALE_PRICE[i],
    land ~ deeds$LAND_SALE_PRICE
  )

  dplyr::summarise(
    deeds, .by = c(DEED_BOOK, DEED_PAGE),
    lots = dplyr::n_distinct(REID),
    homes = sum(LAND_CLASS == "RES/ 1-FAMILY" & TOTAL_BLDG_VALUE_ASSESSED > 0),
    vacant_lots = sum(grepl("^VAC", LAND_CLASS) & TOTAL_BLDG_VALUE_ASSESSED == 0),
    deed_price = sum(allocation)
  )
}

clean_sales <- function(parcels, deeds, reviews) {
  p <- sf::st_drop_geometry(parcels)
  index <- match(p$REID, deeds$REID)
  p$DEED_DATE <- deeds$DEED_DATE[index]
  p$REVENUE_STAMPS <- deeds$REVENUE_STAMPS[index]
  p <- dplyr::left_join(
    p, summarize_deeds(p, deeds), by = c("DEED_BOOK", "DEED_PAGE"),
    na_matches = "never", relationship = "many-to-one"
  )

  # Apply a manual decision only to the exact sale that was reviewed.
  p <- dplyr::left_join(
    p, reviews, by = c("REID", "PKG_SALE_DATE" = "sale_date", "PKG_SALE_PRICE" = "price_usd"),
    na_matches = "never", relationship = "many-to-one"
  )
  p$sale_book <- dplyr::coalesce(p$sale_book, p$DEED_BOOK)
  p$sale_page <- dplyr::coalesce(p$sale_page, p$DEED_PAGE)
  p$sale_id <- paste(p$REID, p$PKG_SALE_DATE, p$sale_book, p$sale_page, sep = "-")
  p$duplicate <- !is.na(p$REID) & duplicated(p[c("sale_id", "PKG_SALE_PRICE")])
  p$vacant <- grepl("^VAC", p$LAND_CLASS)
  p$excluded_type <- !p$LAND_CLASS %in% "RES/ 1-FAMILY" & !p$vacant
  p$nonpositive <- p$PKG_SALE_PRICE <= 0

  # Only combine complete allocations for a house and its unbuilt lots.
  p$shared_deed <- p$lots > 1
  one_home <- p$homes == 1 & p$vacant_lots == p$lots - 1
  current <- p$DEED_DATE == p$PKG_SALE_DATE
  stamps_match <- ceiling(p$deed_price / 500) == p$REVENUE_STAMPS
  combine <- p$shared_deed & one_home & current & stamps_match
  p$sale_price <- ifelse(combine %in% TRUE, p$deed_price, p$PKG_SALE_PRICE)
  p$unusual_price <- p$sale_price < 50000 |
    (!is.na(p$TOTAL_PROP_VALUE) & p$sale_price < 0.25 * p$TOTAL_PROP_VALUE)

  # Preserve every source row and assign one primary reason for reconciliation.
  p$reason <- dplyr::case_when(
    p$duplicate ~ "Duplicate sale",
    is.na(p$PKG_SALE_PRICE) | p$nonpositive ~ "Missing or nonpositive price",
    p$vacant ~ "Vacant lot",
    p$excluded_type ~ "Excluded property type",
    p$sale_decision == "exclude" ~ "Reviewed exclusion",
    p$sale_decision == "hold" ~ "Manual hold",
    p$sale_decision == "use" ~ "Reviewed sale",
    is.na(p$REID) | is.na(p$lots) | !current %in% TRUE ~ "Check sale deed",
    p$shared_deed & p$homes > 1 ~ "Multiple homes on deed",
    p$shared_deed & !combine %in% TRUE ~ "Unresolved shared deed",
    p$unusual_price ~ "Unusual price",
    p$TOTAL_BLDG_VALUE_ASSESSED == 0 ~ "No assessed building value",
    !stamps_match %in% TRUE ~ "Check deed amount",
    .default = "Single-home sale"
  )
  p$decision <- dplyr::case_when(
    p$reason %in% c("Single-home sale", "Reviewed sale") ~ "retained",
    p$duplicate | p$vacant | p$nonpositive | p$excluded_type | is.na(p$PKG_SALE_PRICE) |
      p$reason %in% c("Reviewed exclusion", "Multiple homes on deed") ~ "excluded",
    .default = "unresolved"
  )
  keep <- p$decision == "retained"
  sales <- sf::st_set_geometry(p[keep, ], sf::st_geometry(parcels)[keep])
  stopifnot(nrow(p) == nrow(parcels), !anyDuplicated(sales$sale_id),
            !anyDuplicated(paste(sales$sale_book, sales$sale_page)))
  list(sales = sales, audit = p)
}
