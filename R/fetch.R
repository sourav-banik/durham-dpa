parcel_url <- "https://services2.arcgis.com/G5vR3cOjh6g2Ed8E/arcgis/rest/services/Parcels_NEW/FeatureServer/0"
study_period <- "PKG_SALE_DATE >= DATE '2024-01-01' AND PKG_SALE_DATE < DATE '2026-12-01'"
parcel_fields <- c(
  "OBJECTID_1", "REID", "PIN", "PIN_EXT", "PKG_SALE_DATE", "PKG_SALE_PRICE",
  "LAND_CLASS", "CITY", "TOTAL_PROP_VALUE", "TOTAL_BLDG_VALUE_ASSESSED",
  "DEED_BOOK", "DEED_PAGE"
)

download_study_parcels <- function() {
  layer <- arcgislayers::arc_open(parcel_url)
  expected <- arcgislayers::arc_count(layer, where = study_period)
  fields <- c(parcel_fields, "AUT_SNAPSHOT_DATE", "CITY_PCNT", "FIRE_DISTRICT",
              "FIRE_PCNT", "SPEC_DIST", "SPEC_DIST_PCNT")

  # arc_select pages through the entire date range, including sales above the cap.
  ordering <- "OBJECTID_1 ASC"
  batch_size <- 2000
  parcels <- arcgislayers::arc_select(
    layer, fields = fields, where = study_period,
    orderByFields = ordering, page_size = batch_size
  )
  parcels$PKG_SALE_DATE <- as.Date(parcels$PKG_SALE_DATE, tz = "UTC")
  parcels$AUT_SNAPSHOT_DATE <- as.Date(parcels$AUT_SNAPSHOT_DATE, tz = "UTC")

  # Reject a partial download or a service refresh during paging.
  after <- arcgislayers::arc_open(parcel_url)
  edit <- layer$editingInfo$lastEditDate
  ids <- parcels$OBJECTID_1
  dates <- parcels$PKG_SALE_DATE
  stopifnot(
    length(edit) == 1, edit == after$editingInfo$lastEditDate,
    expected == arcgislayers::arc_count(after, where = study_period),
    length(ids) == expected, !anyNA(ids), !is.unsorted(ids, strictly = TRUE),
    min(dates) >= as.Date("2024-01-01"), max(dates) <= as.Date("2026-11-30")
  )

  query <- data.frame(
    retrieved_utc = format(Sys.time(), tz = "UTC", usetz = TRUE),
    url = parcel_url, where = study_period, fields = paste(fields, collapse = ","),
    order_by = ordering, batch_size, last_edit_ms = edit,
    expected_count = expected, unique_ids = length(unique(ids)),
    first_sale = min(dates), last_sale = max(dates)
  )
  saveRDS(parcels, "data/raw/parcels_study.rds")
  readr::write_csv(query, "data/raw/parcel_query.csv")
  query
}

# Include companion lots with no recorded sale price in the deed review.
download_deed_index <- function() {
  layer <- arcgislayers::arc_open(parcel_url)
  query <- readr::read_csv("data/raw/parcel_query.csv", show_col_types = FALSE)
  stopifnot(layer$editingInfo$lastEditDate == query$last_edit_ms)
  deeds <- arcgislayers::arc_select(
    layer, geometry = FALSE, orderByFields = "OBJECTID_1 ASC", page_size = 2000,
    fields = c("REID", "DEED_BOOK", "DEED_PAGE", "DEED_DATE", "LAND_CLASS",
               "TOTAL_BLDG_VALUE_ASSESSED", "REVENUE_STAMPS", "LAND_SALE_DATE", "LAND_SALE_PRICE"),
    where = paste0("DEED_DATE >= DATE '2024-01-01' OR (", study_period, ")")
  )
  stopifnot(arcgislayers::arc_open(parcel_url)$editingInfo$lastEditDate == query$last_edit_ms)
  deeds$DEED_DATE <- as.Date(deeds$DEED_DATE, tz = "UTC")
  deeds$LAND_SALE_DATE <- as.Date(deeds$LAND_SALE_DATE, tz = "UTC")
  saveRDS(deeds, "data/raw/deed_index.rds")
  nrow(deeds)
}

plot_parcels <- function(parcels, path = "outputs/parcel-check.png") {
  shapes <- sf::st_geometry(parcels)
  # Give each outline the same scale and center it in its own panel.
  boxes <- lapply(shapes, sf::st_bbox)
  span <- max(sapply(boxes, function(b) b[3:4] - b[1:2]))
  limits <- c(-0.6, 0.6) * span

  png(path, width = 1800, height = 640, res = 150)
  on.exit(dev.off())
  par(mfrow = c(1, nrow(parcels)), mar = c(4, 0.4, 2, 0.4),
      oma = c(1, 1, 3, 1), cex = 1, fg = "#17364A")
  for (i in seq_along(shapes)) {
    b <- boxes[[i]]
    plot(shapes[[i]], xlim = mean(b[c(1, 3)]) + limits, ylim = mean(b[c(2, 4)]) + limits,
         col = "#80D5C4", border = "#12675F", lwd = 2, axes = FALSE)
    mtext(paste("REID", parcels$REID[i]), side = 3, line = 0.3, cex = 0.9)
    price <- format(parcels$PKG_SALE_PRICE[i], big.mark = ",", scientific = FALSE)
    mtext(paste0("$", price), side = 1, line = 0.6, font = 2, cex = 1.2)
    mtext(format(parcels$PKG_SALE_DATE[i]), side = 1, line = 2.1, cex = 0.9)
  }
  mtext("Durham County  /  Recorded parcel sales", outer = TRUE, font = 2, cex = 1.4, line = 1)
}
