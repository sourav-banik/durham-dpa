billing_path <- "data/raw/2026_real_property_db_with_bill_amount.csv"

download_billing <- function(path = billing_path) {
  url <- "https://dconc.gov/Tax-Administration1/Documents/2026_real_property_db_with_bill_amount.csv"
  download.file(url, path, mode = "wb")
}

read_billing <- function(path = billing_path) {
  # Keep leading zeros in identifiers and skip all owner and address fields.
  readr::read_csv(
    path, na = c("", "NULL"), name_repair = "unique_quiet",
    col_types = readr::cols_only(
      YEAR = "i", REID = "c", PIN = "c", PIN_EXT = "c", IS_PENDING = "c",
      CITY = "c", CITY_PCNT = "c", FIRE_DISTRICT = "c", FIRE_PCNT = "c",
      SPEC_DIST = "c", SPEC_DIST_PCNT = "c",
      TOTAL_BLDG_VALUE_ASSESSED = "d", TOTAL_PROP_VALUE = "d",
      TOTAL_DEFERRED_VALUE = "d", OTHER_EXMPT = "d", ORIGINAL_BILL_AMOUNT = "d",
      DEED_BOOK = "c", DEED_PAGE = "c",
      PKG_SALE_DATE = readr::col_date("%Y/%m/%d"), PKG_SALE_PRICE = "d"
    )
  )
}

billing_key_counts <- function(bills) {
  count <- function(key, values) {
    n <- table(values)
    data.frame(key, missing_rows = sum(is.na(values)), unique_keys = sum(n == 1),
               repeated_keys = sum(n > 1), repeated_rows = sum(n[n > 1]))
  }

  pin_ext <- paste(bills$PIN, bills$PIN_EXT)
  pin_ext[is.na(bills$PIN) | is.na(bills$PIN_EXT)] <- NA
  rbind(count("REID", bills$REID), count("PIN", bills$PIN), count("PIN + PIN_EXT", pin_ext))
}

prepare_billing <- function(billing, year) {
  bills <- billing[billing$YEAR %in% year, ]
  stopifnot(nrow(bills) > 0)

  # Check Durham bills against the 2026 rates per $100, allowing for rounding.
  reason <- rep(NA_character_, nrow(bills))
  if (year == 2026) {
    expected <- bills$TOTAL_PROP_VALUE * durham_rates_2026[bills$SPEC_DIST] / 100
    difference <- abs(bills$ORIGINAL_BILL_AMOUNT - expected)
    reason[bills$CITY == "DURHAM" & difference > 0.02] <- "Check district bill amount"
  }

  # Keep one review reason per row, giving identifier problems priority.
  partial <- !bills$CITY_PCNT %in% c(NA, "100") | !bills$FIRE_PCNT %in% c(NA, "100") |
    !grepl("^100(,100)*$", bills$SPEC_DIST_PCNT)
  reason[partial] <- "Split district"
  reason[is.na(bills$ORIGINAL_BILL_AMOUNT) | bills$ORIGINAL_BILL_AMOUNT <= 0] <- "Missing or zero bill"
  reason[bills$TOTAL_PROP_VALUE <= 0] <- "Nonpositive assessment"
  reason[bills$OTHER_EXMPT > 0 | bills$TOTAL_DEFERRED_VALUE > 0] <- "Exemption or deferral"
  reason[is.na(bills$TOTAL_PROP_VALUE) | !bills$IS_PENDING %in% "N"] <- "Pending or missing assessment"

  # Flag every copy of a repeated key, including the first occurrence.
  repeated <- function(x) duplicated(x) | duplicated(x, fromLast = TRUE)
  reason[repeated(bills[c("PIN", "PIN_EXT")])] <- "Repeated PIN and extension"
  reason[is.na(bills$PIN) | is.na(bills$PIN_EXT)] <- "Incomplete PIN"
  reason[repeated(bills$REID)] <- "Repeated REID"
  reason[is.na(bills$REID)] <- "Missing REID"

  lookup <- bills[is.na(reason), ]
  review <- bills[!is.na(reason), ]
  review$reason <- reason[!is.na(reason)]
  stopifnot(!anyDuplicated(lookup$REID), all(lookup$YEAR == year))
  list(lookup = lookup, review = review, keys = billing_key_counts(bills))
}

study_bills <- function(parcels, prepared) {
  # Match once per parcel so no join can multiply a bill.
  bills <- prepared$lookup[match(parcels$REID, prepared$lookup$REID), ]
  reason <- prepared$review$reason[match(parcels$REID, prepared$review$REID)]
  reason[is.na(bills$REID) & is.na(reason)] <- "No bill for selected year"

  fields <- c("PIN", "PIN_EXT", "CITY", "CITY_PCNT", "FIRE_DISTRICT", "FIRE_PCNT",
              "SPEC_DIST", "SPEC_DIST_PCNT", "TOTAL_PROP_VALUE", "TOTAL_BLDG_VALUE_ASSESSED")
  for (field in fields) {
    parcel <- parcels[[field]]
    bill <- bills[[field]]
    different <- is.na(parcel) != is.na(bill) | (!is.na(parcel) & parcel != bill)
    reason[is.na(reason) & different] <- paste("Mismatch in", field)
  }

  review <- data.frame(OBJECTID_1 = parcels$OBJECTID_1, REID = parcels$REID, reason)
  lookup <- bills[is.na(reason), ]
  stopifnot(!anyDuplicated(lookup$REID))
  list(lookup = lookup, review = review[!is.na(reason), ])
}

check_parcel_sales <- function(parcels, billing) {
  # Compare both candidate identifiers and the deed before comparing the sale.
  keys <- c("REID", "PIN", "PIN_EXT")
  fields <- c(keys, "DEED_BOOK", "DEED_PAGE", "PKG_SALE_DATE", "PKG_SALE_PRICE")
  checks <- merge(sf::st_drop_geometry(parcels), billing[fields], by = keys,
                  all.x = TRUE, suffixes = c("", "_bill"))
  checks$deed_match <- with(checks, DEED_BOOK == DEED_BOOK_bill & DEED_PAGE == DEED_PAGE_bill)
  checks$sale_match <- with(checks, PKG_SALE_DATE == PKG_SALE_DATE_bill &
                                    PKG_SALE_PRICE == PKG_SALE_PRICE_bill)
  checks[order(checks$OBJECTID_1), ]
}

attach_bills <- function(sales, bills, review = NULL) {
  # The lookup contains verified bills. Keep rejected keys and their review reasons.
  candidates <- bills[c("REID", "ORIGINAL_BILL_AMOUNT")]
  candidates$reason <- rep(NA_character_, nrow(candidates))
  if (!is.null(review)) {
    candidates <- dplyr::bind_rows(candidates, review[c("REID", "reason")])
  }

  # A repeated key carries no amount, even when the two amounts agree.
  repeated <- duplicated(candidates$REID) | duplicated(candidates$REID, fromLast = TRUE)
  candidates$reason[repeated] <- "Repeated REID"
  candidates$ORIGINAL_BILL_AMOUNT[repeated] <- NA_real_
  checks <- dplyr::distinct(candidates)
  names(checks) <- c("REID", "bill_amount", "bill_reason")
  joined <- dplyr::left_join(sales, checks, by = "REID", na_matches = "never",
                             relationship = "many-to-one")
  house_only <- joined$shared_deed & !is.na(joined$bill_amount)
  joined$bill_reason[house_only] <- "House bill covers only one lot"
  joined$bill_status <- dplyr::case_when(
    is.na(joined$REID) ~ "unresolved",
    joined$bill_reason == "No bill for selected year" ~ "unmatched",
    grepl("Repeated|Incomplete|Mismatch|Missing REID", joined$bill_reason) ~ "unresolved",
    !is.na(joined$bill_reason) ~ "matched but unsuitable",
    is.na(joined$bill_amount) ~ "unmatched",
    .default = "comparable"
  )
  joined$bill_amount[joined$bill_status != "comparable"] <- NA_real_
  stopifnot(identical(sales$sale_id, joined$sale_id), nrow(sales) == nrow(joined))
  joined
}
