city_url <- "https://services2.arcgis.com/G5vR3cOjh6g2Ed8E/ArcGIS/rest/services/CoD_Boundary/FeatureServer/1"
tract_url <- "https://www2.census.gov/geo/tiger/TIGER2026/TRACT/tl_2026_37_tract.zip"

download_boundaries <- function() {
  query <- paste0(city_url, "/query?where=1%3D1&outFields=OBJECTID%2CLOCALGOV%2CShape__Area",
                  "&returnGeometry=true&outSR=2264&f=geojson")
  download.file(query, "data/raw/city_2026.geojson", mode = "wb")

  # Read the statewide archive in a temporary location and retain only Durham tracts.
  archive <- tempfile(fileext = ".zip")
  download.file(tract_url, archive, mode = "wb")
  shp <- paste0("/vsizip/", normalizePath(archive, winslash = "/"), "/tl_2026_37_tract.shp")
  tracts <- sf::st_read(shp, quiet = TRUE)
  durham <- tracts[tracts$COUNTYFP == "063", c("GEOID", "NAME")]
  saveRDS(durham, "data/raw/tracts_2026.rds")
}

read_boundaries <- function() {
  # Rebuild nested city rings from linework and check against the published area.
  city <- sf::st_read("data/raw/city_2026.geojson", quiet = TRUE)
  limits <- sf::st_make_valid(sf::st_geometry(city), geos_method = "valid_linework")
  stopifnot(sf::st_is_valid(limits), abs(as.numeric(sf::st_area(limits)) - city$Shape__Area) < 1)
  tracts <- readRDS("data/raw/tracts_2026.rds")
  list(city = sf::st_transform(limits, 2264), tracts = sf::st_transform(tracts, 2264))
}

boundary_checks <- function(sales, city, tracts) {
  lots <- sf::st_geometry(sales)
  points <- sf::st_point_on_surface(lots)
  inside <- lengths(sf::st_within(points, city)) == 1
  matches <- sf::st_within(points, tracts)

  # Check lots on either side of a line, including points outside the city.
  city_edge <- lengths(sf::st_intersects(lots, sf::st_boundary(city))) > 0
  tract_edge <- lengths(sf::st_intersects(lots, sf::st_boundary(sf::st_geometry(tracts)))) > 0
  disagreement <- inside != (sales$CITY %in% "DURHAM")
  review <- city_edge | tract_edge | disagreement | lengths(matches) != 1
  sf::st_sf(sale_id = sales$sale_id, REID = sales$REID, CITY = sales$CITY,
            CITY_PCNT = sales$CITY_PCNT, parcel_inside = inside, tract_matches = lengths(matches),
            city_edge = city_edge, tract_edge = tract_edge, disagreement = disagreement,
            review = review, geometry = points)
}

download_boundary_evidence <- function(ids) {
  buildings <- arcgislayers::arc_open(
    "https://webgis.durhamnc.gov/server/rest/services/PublicWorksServices/DurhamGISReferenceLayers/MapServer/104"
  )
  addresses <- arcgislayers::arc_open(
    "https://services2.arcgis.com/G5vR3cOjh6g2Ed8E/ArcGIS/rest/services/Active_Addresses/FeatureServer/0"
  )
  # Only retrieve parcel identifiers and geometry for the review cases.
  keys <- paste0("('", paste(ids, collapse = "','"), "')")
  footprints <- arcgislayers::arc_select(
    buildings, fields = c("OBJECTID", "PARCELID"),
    where = paste("IMPERVIOUSTYPE = 'BUILDING' AND PARCELID IN", keys)
  )
  saveRDS(footprints, "data/raw/boundary_buildings.rds")
  locations <- arcgislayers::arc_select(
    addresses, fields = c("OBJECTID", "PARCEL_ID"), where = paste("PARCEL_ID IN", keys)
  )
  saveRDS(locations, "data/raw/boundary_points.rds")
}

# Request a square aerial view in the same State Plane coordinates as the parcel.
parcel_window <- function(lot) {
  box <- sf::st_bbox(lot)
  half <- max(box[3:4] - box[1:2]) * 0.65
  center <- (box[1:2] + box[3:4]) / 2
  round(c(center - half, center + half), 2)
}

download_aerials <- function(sales, ids) {
  url <- "https://webgis2.durhamnc.gov/server/rest/services/Rasters/Ortho2025/MapServer/export"
  for (id in ids) {
    box <- parcel_window(sales[sales$REID == id, ])
    request <- paste0(url, "?bbox=", paste(box, collapse = ","),
                      "&bboxSR=2264&imageSR=2264&size=600,600&format=jpg&f=image")
    download.file(request, paste0("data/raw/ortho_", id, ".jpg"), mode = "wb", quiet = TRUE)
  }
}

# Draw each parcel over Durham's aerial imagery using the requested map extent.
plot_boundary_checks <- function(sales, layers, locations, review, path) {
  png(path, width = 2000, height = 610, res = 144)
  on.exit(dev.off())
  par(mfrow = c(1, 5), mar = c(1.7, 0.3, 2, 0.3), oma = c(4, 1, 3, 1),
      xaxs = "i", yaxs = "i", pty = "s", cex = 1, fg = "#183846")
  for (id in review$REID) {
    lot <- sf::st_geometry(sales[sales$REID == id, ])
    box <- parcel_window(lot)
    photo <- suppressWarnings(terra::rast(paste0("data/raw/ortho_", id, ".jpg")))
    plot(lot, xlim = box[c(1, 3)], ylim = box[c(2, 4)], axes = FALSE, asp = 1)
    rasterImage(as.raster(terra::as.array(photo) / 255), box[1], box[2], box[3], box[4])
    plot(layers$city, col = "#FFBD411C", border = NA, add = TRUE)
    plot(lot, border = "white", lwd = 2, add = TRUE)
    plot(sf::st_boundary(layers$city), col = "#ffb536", lwd = 3, add = TRUE)
    plot(sf::st_boundary(sf::st_geometry(layers$tracts)), col = "#33ecff", lwd = 3, add = TRUE)
    plot(sf::st_point_on_surface(lot), pch = 21, bg = "white", col = "black", cex = 1.4, add = TRUE)
    address <- locations[locations$PARCEL_ID == id, ]
    plot(sf::st_geometry(address), pch = 23, bg = "#ff5695", col = "black", cex = 1.7, add = TRUE)
    row <- review[review$REID == id, ]
    if (row$point_source == "building") {
      plot(sf::st_geometry(row), pch = 22, bg = "#99ff70", col = "black", cex = 1.5, add = TRUE)
    }
    label <- if (row$retained) paste("Tract", row$GEOID) else "Outside study area"
    mtext(label, side = 1, line = 0.25, cex = 0.82)
    mtext(paste("REID", id), side = 3, line = 0.5, cex = 0.95)
  }
  mtext("Durham  /  Boundary review", outer = TRUE, font = 2, cex = 1.35, line = 1)
  mtext("White outline   Parcel    |    Amber   City area    |    Cyan   Tract line    |    Circle   Initial point    |    Diamond   Address    |    Square   Corrected point",
        outer = TRUE, side = 1, line = 0.8, cex = 0.9)
  mtext("Durham GIS   /   2025 aerial photography   /   2026 boundaries   /   North up   /   Scale varies by parcel",
        outer = TRUE, side = 1, line = 2.4, cex = 0.8)
}

tract_ids <- function(points, tracts) {
  matches <- sf::st_within(points, tracts)
  vapply(matches, function(i) {
    if (length(i) == 1) tracts$GEOID[i] else NA_character_
  }, character(1))
}

review_boundaries <- function(sales, checks, layers, locations, buildings, notes) {
  cases <- checks[checks$review, ]
  lots <- sf::st_geometry(sales)[checks$review]
  city <- layers$city

  # Compare parcel area and all candidate tracts with the initial point.
  pieces <- sf::st_intersection(lots, city)
  i <- attr(pieces, "idx")[, 1]
  cases$city_area_pct <- 0
  cases$city_area_pct[i] <- round(100 * as.numeric(sf::st_area(pieces) / sf::st_area(lots[i])), 4)
  hits <- sf::st_intersects(lots, layers$tracts)
  cases$tracts_touched <- vapply(hits, function(j) {
    paste(layers$tracts$GEOID[j], collapse = ",")
  }, character(1))

  # Compare mapped locations only within the corresponding parcel.
  address_inside <- lengths(sf::st_within(locations, city)) == 1
  address_cases <- match(locations$PARCEL_ID, cases$REID)
  stopifnot(all(mapply(`%in%`, address_cases, sf::st_within(locations, lots))))
  cases$addresses <- tabulate(address_cases, nrow(cases))
  cases$addresses_inside <- tabulate(address_cases[address_inside], nrow(cases))

  buildings <- buildings[order(sf::st_area(buildings), decreasing = TRUE), ]
  main <- buildings[!duplicated(buildings$PARCELID), ]
  building_points <- sf::st_point_on_surface(sf::st_geometry(main))
  stopifnot(all(mapply(`%in%`, match(main$PARCELID, cases$REID), sf::st_within(building_points, lots))))
  b <- match(cases$REID, main$PARCELID)
  cases$building_inside <- (lengths(sf::st_within(main, city)) == 1)[b]
  cases$building_tract <- tract_ids(building_points, layers$tracts)[b]

  # Use a building point only for a documented correction.
  cases <- dplyr::left_join(cases, notes, by = "REID", relationship = "many-to-one")
  use_building <- cases$point_source %in% "building"
  sf::st_geometry(cases)[use_building] <- building_points[b[use_building]]
  cases$point_source[!use_building] <- "parcel"
  cases
}

assign_tracts <- function(sales, checks, cases, layers) {
  points <- sf::st_geometry(checks)
  points[checks$review] <- sf::st_geometry(cases)
  stopifnot(all(mapply(`%in%`, seq_along(points), sf::st_within(points, sales))))

  # Keep the full sale list until both spatial decisions are recorded.
  inside <- lengths(sf::st_within(points, layers$city)) == 1
  geoid <- tract_ids(points, layers$tracts)
  single <- !is.na(geoid)
  keep <- inside & single
  sales$GEOID <- geoid
  sf::st_geometry(sales) <- points
  cases$inside <- inside[checks$review]
  cases$GEOID <- geoid[checks$review]
  cases$retained <- keep[checks$review]
  list(sales = sales[keep, ], review = cases,
       counts = data.frame(before_join = nrow(checks), after_join = nrow(sales),
                           outside_city = sum(!inside), unresolved_inside = sum(inside & !single),
                           retained = sum(keep), represented_tracts = length(unique(geoid[keep]))))
}
