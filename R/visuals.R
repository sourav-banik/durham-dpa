comparison_chart <- function(city) {
  # The two ends show the citywide share before and after assistance is available.
  city$label <- paste0(city$household, "   $", city$annual_income / 1000, "k")
  city$label <- factor(city$label, levels = rev(city$label))
  ink <- "#19384b"
  teal <- "#007565"

  ggplot2::ggplot(city, ggplot2::aes(y = label)) +
    ggplot2::geom_segment(ggplot2::aes(x = pct_without, xend = pct_with_option, yend = label),
                          linewidth = 2, colour = "#9bd5c8") +
    ggplot2::geom_point(ggplot2::aes(x = pct_without, colour = "Without help"), size = 3.5) +
    ggplot2::geom_point(ggplot2::aes(x = pct_with_option, colour = "With help available"), size = 3.5) +
    ggplot2::geom_text(ggplot2::aes(x = pct_without, label = sprintf("%.2f%%", pct_without)),
                       hjust = 1, nudge_x = -1.4, size = 4.6, colour = ink) +
    ggplot2::geom_text(ggplot2::aes(x = pct_with_option, label = sprintf("%.2f%%", pct_with_option)),
                       hjust = 0, nudge_x = 1.4, size = 4.6, colour = teal, fontface = "bold") +
    ggplot2::scale_colour_manual(values = c("Without help" = ink, "With help available" = teal),
                                 breaks = c("Without help", "With help available")) +
    ggplot2::scale_x_continuous(limits = c(-5, 46), breaks = seq(0, 40, 10),
                                 labels = function(x) paste0(x, "%"), expand = c(0, 0)) +
    ggplot2::labs(title = "Share of sales within budget", colour = NULL, x = NULL, y = NULL,
                  caption = sprintf("Durham  /  %s usable sales, Jan 2024 – Nov 2026  /  2026 taxes",
                                    format(city$usable_sales[1], big.mark = ","))) +
    ggplot2::theme_minimal(base_size = 13) +
    ggplot2::theme(
      plot.title = ggplot2::element_text(face = "bold", size = 18, colour = ink),
      plot.title.position = "plot", plot.caption.position = "plot",
      plot.caption = ggplot2::element_text(hjust = 0, colour = "#506676",
                                           margin = ggplot2::margin(t = 10)),
      legend.position = "top", legend.justification = "left", legend.location = "plot",
      legend.margin = ggplot2::margin(), legend.text = ggplot2::element_text(colour = ink, size = 12),
      panel.grid = ggplot2::element_blank(),
      panel.grid.major.x = ggplot2::element_line(colour = "#dce6e5", linewidth = 0.35),
      axis.text.y = ggplot2::element_text(face = "bold", colour = ink, size = 12),
      axis.text.x = ggplot2::element_text(colour = "#506676", size = 11),
      plot.margin = ggplot2::margin(8, 8, 8, 8)
    )
}

affordability_map <- function(tracts, summary, city, losses, chart) {
  summary$fill <- tract_fill(summary)
  joined <- dplyr::left_join(tracts, summary, by = "GEOID", relationship = "one-to-many")
  start <- joined[joined$household == "B", ]

  # Draw the boundaries once. Household and tax controls reuse the same shapes.
  map <- leaflet::leaflet(start, elementId = "tract-map", height = "100%",
    sizingPolicy = leaflet::leafletSizingPolicy(browser.fill = FALSE),
    options = leaflet::leafletOptions(zoomSnap = 0.1, scrollWheelZoom = FALSE, minZoom = 9,
                                     attributionControl = FALSE, maxZoom = 17)) |>
    leaflet::addPolygons(layerId = ~GEOID, fillColor = ~fill, fillOpacity = 1,
                         color = "#ffffff", weight = 1.15, smoothFactor = 0.4)

  read_text <- function(path) paste(readLines(path, encoding = "UTF-8"), collapse = "\n")
  panel <- read_text("reports/map.html")
  panel <- sub("CHART_IMAGE", base64enc::dataURI(file = chart, mime = "image/png"), panel, fixed = TRUE)
  views <- list(tracts = sf::st_drop_geometry(joined), city = city,
                losses = losses, colours = tract_colours)
  viewport <- htmltools::tags$meta(name = "viewport", content = "width=device-width, initial-scale=1")
  style <- htmltools::tags$style(htmltools::HTML(read_text("reports/map.css")))
  map |>
    htmlwidgets::prependContent(htmltools::tags$head(viewport, style), htmltools::HTML(panel)) |>
    htmlwidgets::onRender(read_text("reports/map.js"), data = views)
}
