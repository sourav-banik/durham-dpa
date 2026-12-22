library(shiny)

# Share a single prepared dataset across sessions.
rules <- read.csv("config/rules.csv")
costs <- read.csv("config/costs.csv")
default <- subset(read.csv("config/scenarios.csv"), household == "B")
full_path <- "data/processed/dashboard.rds"
demo <- Sys.getenv("DURHAM_DPA_SAMPLE") == "true" || !file.exists(full_path)
path <- if (demo) "outputs/sample/dashboard.rds" else full_path
if (!file.exists(path)) stop("Run Rscript run_analysis.R --sample or --full first.")

dashboard <- readRDS(path)
tracts <- dashboard$tracts
sales <- dashboard$sales
example_assessment <- if (demo) sales$TOTAL_PROP_VALUE[sales$sale_id == "S002"] else 320000
term <- rules$value[rules$rule == "forgiveness_period"]
rate <- durham_rates_2026[["CAPITAL FINANCE"]]

money <- function(x) {
  paste0(ifelse(x < 0, "-$", "$"), formatC(abs(x), format = "f", digits = 2, big.mark = ","))
}
count <- function(x) formatC(x, format = "d", big.mark = ",")

ui <- fluidPage(
  tags$head(tags$link(rel = "stylesheet", href = "calculator.css")),
  title = "Durham home affordability calculator",
  tags$main(
    tags$header(
      div(class = "kicker", if (demo) "Fictional demo" else "Durham, North Carolina  /  Down payment assistance"),
      h1("Home affordability calculator"),
      if (demo) {
        p("All sales, bills and map areas are fictional. The calculator uses 2026 rules.")
      } else {
        p("Estimates based on recorded sales from January 2024 through November 2026 and 2026 property taxes.")
      }
    ),
    div(class = "inputs card",
      selectInput("size", "Household size", rules$household_size[rules$rule == "income_limit"],
                  selected = default$household_size, selectize = FALSE),
      numericInput("income", "Annual income ($)", default$annual_income, min = 0, step = 1000),
      numericInput("cash", "Available cash ($)", default$available_cash, min = 0, step = 500),
      numericInput("debt", "Other debt ($/mo)", default$monthly_debt, min = 0, step = 50),
      numericInput("rate", "Mortgage rate (%)", 100 * costs$value[costs$assumption == "mortgage_rate"],
                   min = 0, step = 0.1),
      selectInput("tax", "Property tax increase", setNames(seq(0, 20, 5), paste0(seq(0, 20, 5), "%")),
                  selectize = FALSE)
    ),
    div(class = "columns",
      tags$section(class = "card area",
        h2("Homes within reach"),
        uiOutput("totals"),
        h3("Share affordable only with assistance"),
        div(class = "key", lapply(seq_along(tract_colours), function(i) {
          span(style = paste0("border-color:", tract_colours[i]),
               c("0–<5%", "5–<15%", "15–<30%", "30–<50%", "50%+")[i])
        })),
        div(class = "samples", span("1–9 sales"), span("No data"), "Select a tract for details."),
        leaflet::leafletOutput("map", height = "420px"),
        p(class = "note", "Lost homes were affordable at 0% but exceed your budget at the selected tax increase.")
      ),
      tags$section(class = "card home",
        h2("Example purchase"),
        p("These two amounts affect this example only."),
        div(class = "amounts",
          numericInput("price", "Home price ($)", 320000, min = 1, step = 5000),
          numericInput("assessment", "Assessment ($)", example_assessment, min = 1, step = 5000)
        ),
        uiOutput("worksheet"),
        div(class = "repayment",
          sliderInput("years", "Expected years in the home", min = 0, max = term,
                      value = 5, step = 1, ticks = FALSE, width = "100%"),
          uiOutput("balance"),
          p(sprintf(paste("The city loan has no interest or monthly payments. After each full year",
                          "you live in the home, Durham forgives one of %d equal parts of the loan.",
                          "If you sell, move out, transfer ownership or default on the mortgage,",
                          "you may have to repay the remaining balance."), term))
        )
      )
    ),
    tags$footer("These estimates are not an eligibility decision or a loan offer. The example uses",
                sprintf("the standard Durham rate of $%.4f per $100. The map uses each sale’s district.", rate))
  )
)

server <- function(input, output, session) {
  buyer <- reactive({
    req(input$size, input$income >= 0, input$cash >= 0, input$debt >= 0)
    data.frame(household = "Your household", household_size = as.integer(input$size),
               annual_income = input$income, available_cash = input$cash, monthly_debt = input$debt)
  })
  financing <- reactive({
    req(input$rate >= 0)
    costs$value[costs$assumption == "mortgage_rate"] <- input$rate / 100
    costs
  })
  increase <- reactive(as.numeric(req(input$tax)) / 100)

  # Compare each home with the same buyer at the original and selected tax levels.
  baseline <- reactive(compare_purchases(sales, buyer(), financing(), rules))
  results <- reactive({
    current <- baseline()
    if (increase() > 0) {
      adjusted <- sales
      adjusted$monthly_tax <- adjusted_tax(sales$monthly_tax, increase())
      current <- compare_purchases(adjusted, buyer(), financing(), rules)
    }
    lost <- can_buy(baseline()) & !can_buy(current)
    current$bill_status <- sales$bill_status
    area <- affordability_summary(current, tracts$GEOID)
    area$lost <- tabulate(match(current$GEOID[lost], area$GEOID), nbins = nrow(area))
    list(city = affordability_summary(current), area = area)
  })

  output$totals <- renderUI({
    city <- results()$city
    div(class = "totals",
        div(strong(count(city$affordable_with_option)), "Affordable"),
        div(strong(count(city$additional_homes)), "Added by aid"),
        div(strong(count(sum(results()$area$lost))), "Lost to tax"),
        p(sprintf("Of %s usable sales, %s fit without assistance. Another %s lack tax estimates.",
                  count(city$usable_sales), count(city$affordable_without), count(city$missing_tax_sales))))
  })

  # Update the tract colors and popups without resetting the map's zoom.
  output$map <- leaflet::renderLeaflet({
    box <- sf::st_bbox(tracts)
    leaflet::leaflet(options = leaflet::leafletOptions(zoomSnap = 0.1, scrollWheelZoom = FALSE)) |>
      leaflet::fitBounds(box[[1]], box[[2]], box[[3]], box[[4]])
  })
  observe({
    area <- results()$area
    area$fill <- tract_fill(area)
    shapes <- dplyr::left_join(tracts, area, by = "GEOID")
    details <- with(shapes, sprintf(
      paste0("Usable sales: %d<br>Without help: %.2f%%<br>With help available: %.2f%%",
             "<br>Newly affordable: %d (%.2f%%)<br>Lost at +%s%% tax: %d"),
      usable_sales, pct_without, pct_with_option, additional_homes, gain_pp, input$tax, lost))
    details[shapes$usable_sales == 0] <- "No data"
    label <- if (demo) "Fictional sales: " else "Recorded sales: "
    popup <- with(shapes, paste0("<b>Tract ", tract, "</b><br>", label, retained_sales, "<br>", details))
    leaflet::leafletProxy("map", data = shapes) |>
      leaflet::clearShapes() |>
      leaflet::addPolygons(layerId = ~GEOID, fillColor = ~fill, fillOpacity = 1,
                           color = "white", weight = 1.1, popup = popup)
  })

  # Price and buyer inputs determine the city award independently of tax and time.
  aid <- reactive({
    req(input$price > 0)
    b <- buyer()
    maximum_award(input$price, b$annual_income, b$household_size, b$available_cash, rules)
  })
  output$worksheet <- renderUI({
    req(input$assessment > 0)
    b <- buyer()
    budget <- monthly_budget(b$annual_income, b$monthly_debt, rules)$budget
    original <- property_tax(input$assessment, rate)$monthly_tax
    tax <- adjusted_tax(original, increase())
    loan <- closing_worksheet(input$price, b$available_cash, c(0, aid()$award), tax, financing(), rules)
    fits <- loan$cash_ok & loan$monthly_payment <= budget
    verdict <- ifelse(fits, "Fits", "Out of reach")
    if (aid()$award == 0) verdict[2] <- "Unavailable"
    row <- function(label, values) tags$tr(tags$th(label), tags$td(values[1]), tags$td(values[2]))
    tagList(
      div(class = "highlight", "Monthly housing budget", strong(money(budget))),
      tags$table(
        tags$thead(row("Estimate", c("Without help", "With help"))),
        tags$tbody(
          row("City assistance", money(loan$assistance)),
          row("First mortgage", money(loan$first_mortgage)),
          row("Cash shortfall", money(loan$unpaid_fees + loan$down_payment_shortfall)),
          row("Principal & interest", money(loan$principal_interest)),
          row("Insurance & dues", money(loan$homeowners_insurance + loan$mortgage_insurance + loan$dues)),
          row("Property tax", money(loan$monthly_tax)),
          row("Total per month", money(loan$monthly_payment)),
          row("Payment increase from tax", money(loan$monthly_tax - original)),
          row("Budget left", money(budget - loan$monthly_payment)),
          row("Result", verdict)
        )
      ),
      if (aid()$award == 0) p(class = "notice", aid()$reason),
      if (b$available_cash > rules$value[rules$rule == "liquid_asset_threshold"])
        p(class = "notice", "Higher liquid assets may reduce the award. Confirm with the city.")
    )
  })
  output$balance <- renderUI({
    due <- city_balance(aid()$award, input$years * 12, rules)
    div(class = "highlight", paste("City balance after year", input$years), strong(money(due)))
  })
}

shinyApp(ui, server)
