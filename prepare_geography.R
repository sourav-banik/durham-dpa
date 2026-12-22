source("R/geography.R")

# Use North Carolina State Plane coordinates in US survey feet for every layer.
sales <- sf::st_transform(readRDS("data/processed/sales.rds"), 2264)
if (!all(file.exists(c("data/raw/city_2026.geojson", "data/raw/tracts_2026.rds")))) {
  download_boundaries()
}
layers <- read_boundaries()
checks <- boundary_checks(sales, layers$city, layers$tracts)

# Fetch evidence only for the parcels selected for review.
if (!all(file.exists(c("data/raw/boundary_points.rds", "data/raw/boundary_buildings.rds")))) {
  download_boundary_evidence(checks$REID[checks$review])
}
locations <- sf::st_transform(readRDS("data/raw/boundary_points.rds"), 2264)
buildings <- sf::st_transform(readRDS("data/raw/boundary_buildings.rds"), 2264)
notes <- readr::read_csv("docs/boundary-review.csv", col_types = readr::cols(.default = "c"))

cases <- review_boundaries(sales, checks, layers, locations, buildings, notes)
result <- assign_tracts(sales, checks, cases, layers)
homes <- result$sales
stopifnot(!anyDuplicated(homes$sale_id), all(lengths(sf::st_within(homes, layers$city)) == 1),
          all(tract_ids(homes, layers$tracts) == homes$GEOID))

# Keep points with the sales and store the tract polygons separately.
saveRDS(homes, "data/processed/sales_with_tracts.rds")
saveRDS(layers$tracts, "data/processed/tracts_2026.rds")
saveRDS(layers$city, "data/processed/city_2026.rds")
readr::write_csv(sf::st_drop_geometry(result$review), "data/processed/boundary_review.csv")
readr::write_csv(result$counts, "outputs/geography-counts.csv")

images <- paste0("data/raw/ortho_", notes$REID, ".jpg")
download_aerials(sales, notes$REID[!file.exists(images)])
examples <- result$review[match(notes$REID, result$review$REID), ]
plot_boundary_checks(sales, layers, locations, examples[1:5, ], "outputs/boundary-check.png")
plot_boundary_checks(sales, layers, locations, examples[6:10, ], "outputs/boundary-check-2.png")
