research_file <- function(url) {
  path <- file.path("data/raw", basename(url))
  if (!file.exists(path)) download.file(url, path, mode = "wb")
  path
}

durham_renters <- function() {
  zip <- research_file("https://www2.census.gov/programs-surveys/acs/data/pums/2024/1-Year/csv_hnc.zip")
  path <- unzip(zip, "psam_h37.csv", exdir = tempdir())
  housing <- readr::read_csv(path, col_select = c(SERIALNO, PUMA, TEN, NP, HINCP, ADJINC,
                             starts_with("WGTP")), col_types = readr::cols(PUMA = "c", SERIALNO = "c"))
  # One housing record per renter household, including units occupied without cash rent.
  renters <- subset(housing, PUMA %in% c("01301", "01302") & TEN %in% c(3, 4))
  stopifnot(!anyDuplicated(renters$SERIALNO))
  renters$income <- renters$HINCP * renters$ADJINC / 1e6
  as.data.frame(renters)
}

puma_coverage <- function() {
  layer <- function(name) {
    file <- paste0("tl_2024_37_", name)
    url <- paste0("https://www2.census.gov/geo/tiger/TIGER2024/", toupper(name), "/", file, ".zip")
    zip <- normalizePath(research_file(url), winslash = "/")
    sf::st_read(paste0("/vsizip/", zip, "/", file, ".shp"), quiet = TRUE)
  }
  # Compare polygon areas in an equal-area projection, without prorating households.
  places <- layer("place")
  pumas <- layer("puma20")
  city <- sf::st_transform(sf::st_geometry(places[places$GEOID == "3719000", ]), 5070)
  region <- sf::st_union(sf::st_transform(sf::st_geometry(
    pumas[pumas$PUMACE20 %in% c("01301", "01302"), ]), 5070))
  overlap <- sf::st_area(sf::st_intersection(region, city))
  data.frame(city_area_covered_pct = as.numeric(100 * overlap / sf::st_area(city)),
             puma_area_in_city_pct = as.numeric(100 * overlap / sf::st_area(region)))
}

estimate_renters <- function(renters, homes, rules, costs) {
  design <- tidycensus::to_survey(renters, type = "housing", class = "survey")
  total <- function(flag) {
    result <- survey::svytotal(matrix(as.numeric(flag), ncol = 1), design)
    data.frame(records = sum(flag), households = as.numeric(coef(result)),
               moe90 = round(1.645 * as.numeric(survey::SE(result))))
  }
  # HUD 2024 HOME low-income limits for Durham-Chapel Hill, sizes 1 through 8.
  historical <- c(59300, 67800, 76250, 84700, 91500, 98300, 105050, 111850)
  limits <- subset(rules, rule == "income_limit")
  size <- renters$NP
  income <- renters$income
  limit <- limits$value[match(size, limits$household_size)]
  passed <- !is.na(limit) & income <= limit
  groups <- list(all_renters = size > 0, below_2024 = size <= 8 & income < historical[size],
                 within_2026 = passed, size_unrated = is.na(limit))
  screens <- dplyr::bind_rows(lapply(groups, total), .id = "screen")
  breakdown <- function(groups) {
    dplyr::bind_rows(lapply(levels(groups), function(band) {
      group <- groups == band
      screened <- total(group & passed)
      data.frame(band, total(group), within_2026 = screened$households, moe90_within = screened$moe90)
    }))
  }
  by_size <- factor(pmin(size, 4), labels = c("1", "2", "3", "4+"))
  by_income <- cut(income, c(-Inf, 40000, 60000, 80000, Inf), right = FALSE,
                   labels = c("Under $40k", "$40k to under $60k", "$60k to under $80k", "$80k and up"))

  # A renter gains an option if at least one identical sale fits only with assistance.
  scenarios <- expand.grid(cash = c(5000, 16000, 25000), debt = c(0, 300, 900))
  counts <- lapply(seq_len(nrow(scenarios)), function(i) {
    cash <- scenarios$cash[i]
    budgets <- monthly_budget(income, scenarios$debt[i], rules)$budget
    # Income and size were screened above. Use a qualifying profile for price and cash checks.
    aid <- maximum_award(homes$sale_price, 0, 3, cash, rules)$award
    before <- closing_worksheet(homes$sale_price, cash, 0, homes$monthly_tax, costs, rules)
    after <- closing_worksheet(homes$sale_price, cash, aid, homes$monthly_tax, costs, rules)
    gains <- vapply(budgets, function(b) {
      any(aid > 0 & after$cash_ok & after$monthly_payment <= b &
            (!before$cash_ok | before$monthly_payment > b))
    }, logical(1))
    total(passed & gains)
  })
  list(screens = screens, sizes = breakdown(by_size), income = breakdown(by_income),
       scenarios = cbind(scenarios, usable_sales = nrow(homes), dplyr::bind_rows(counts)))
}
