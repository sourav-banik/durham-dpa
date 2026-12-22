source("R/map.R")
source("R/visuals.R")

tracts <- map_tracts(readRDS("data/processed/tracts_2026.rds"), readRDS("data/processed/city_2026.rds"))
city <- readr::read_csv("outputs/affordability-city.csv", show_col_types = FALSE)
households <- readr::read_csv("config/scenarios.csv", show_col_types = FALSE)
city <- dplyr::left_join(city, households, by = "household")
by_tract <- readr::read_csv("outputs/affordability-tracts.csv",
                            col_types = readr::cols(GEOID = "c"))

# The zero-increase baseline and the four tax runs share a fixed set of sales.
runs <- readr::read_csv("outputs/sensitivity-tracts.csv", na = "Unavailable",
                        col_types = readr::cols(GEOID = "c"))
losses <- subset(runs, setting == "tax_increase",
                 select = c(household, GEOID, value, lost_homes, pct_lost))
stopifnot(all(losses$lost_homes[losses$value == 0] == 0))

chart <- "outputs/household-comparison.png"
ggplot2::ggsave(chart, comparison_chart(city), device = grDevices::png, width = 7.5, height = 3.6,
                dpi = 200, bg = "white", type = "cairo")
# Render in the session's temporary directory so only the standalone HTML remains.
map <- affordability_map(tracts, by_tract, city, losses, chart)
map_file <- tempfile(fileext = ".html")
htmlwidgets::saveWidget(
  map, map_file, selfcontained = TRUE, background = "#f6f7f5",
  title = "Durham down payment assistance | Recorded sales, Jan 2024 – Nov 2026"
)
stopifnot(file.copy(map_file, "outputs/affordability-map.html", overwrite = TRUE))

# Publish just the calculator inputs. Replace parcel and deed IDs with row numbers.
sales <- sf::st_drop_geometry(readRDS("data/processed/sales_with_tracts.rds"))
sales <- sales[c("GEOID", "sale_price", "monthly_tax", "bill_status")]
sales$sale_id <- seq_len(nrow(sales))
saveRDS(list(tracts = tracts, sales = sales), "data/processed/dashboard.rds")

# Use an explicit list so county files and development tools stay out of the Shiny app.
files <- c(
  "app.R", "www/calculator.css", "data/processed/dashboard.rds",
  "config/rules.csv", "config/costs.csv", "config/scenarios.csv",
  "R/affordability.R", "R/map.R", "R/mortgage.R", "R/property_tax.R", "R/scenarios.R", "R/summary.R"
)
zip::zip("outputs/durham-dpa-app.zip", files)
