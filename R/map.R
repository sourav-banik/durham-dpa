map_tracts <- function(tracts, city) {
  # Show only the portion of each tract inside the study area.
  shapes <- sf::st_intersection(sf::st_geometry(tracts), city)
  i <- attr(shapes, "idx")[, 1]
  clipped <- sf::st_sf(GEOID = tracts$GEOID[i], tract = tracts$NAME[i],
                        geometry = sf::st_cast(shapes, "MULTIPOLYGON"))
  sf::st_transform(clipped, 4326)
}

tract_colours <- c("#bce5dd", "#7ed1b4", "#35ac9a", "#09787e", "#183e5a")

tract_fill <- function(summary) {
  fill <- tract_colours[findInterval(summary$gain_pp, c(0, 5, 15, 30, 50))]
  fill[summary$usable_sales < 10] <- "#f7c46d"
  fill[summary$usable_sales == 0] <- "#a7b4bf"
  fill
}
