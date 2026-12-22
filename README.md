# Durham down payment assistance

This project examines which Durham home sales would fit a household's budget
with and without the city's down payment assistance.

## Run or deploy the dashboard

From the project root, run `shiny::runApp()` in R after building either
dataset below. The app prefers the full study when both are present.

For deployment, extract `outputs/durham-dpa-app.zip` and use the folder
containing `app.R` as the Shiny app directory. The host needs R, shiny,
dplyr, leaflet and sf. The archive contains the calculator, its stylesheet,
model functions, three settings files and a prepared dataset. It omits
parcel and deed identifiers, individual bill amounts and raw downloads.
Publish the standalone HTML reports separately if needed.

The full run builds the ZIP locally. To refresh it after editing the app,
run `Rscript prepare_visuals.R` with the full analysis outputs in place.
Rebuild the full study after changing model inputs.

## Start with the fictional demo

Use a fresh checkout with R 4.5.1 and Quarto 1.9.38 on your PATH. Open a
terminal in the directory containing `durham-dpa.Rproj`. The first command
uses `.Rprofile` to install renv and may need internet access to CRAN.
Keep the hidden files when copying the project.

```sh
Rscript -e "renv::restore(prompt = FALSE)"
Rscript -e "testthat::test_dir('tests/testthat')"
Rscript run_analysis.R --sample
quarto render reports/sample-brief.qmd
Rscript -e "Sys.setenv(DURHAM_DPA_SAMPLE='true'); shiny::runApp(launch.browser=TRUE)"
```

Open `reports/sample-brief.html` in a browser. The dashboard and brief
should both say **Fictional demo**. Stop the dashboard with Ctrl+C.
The sample uses only [invented sales](data/sample/sales.csv), [invented bills](data/sample/billing.csv)
and local configuration. It writes to `outputs/sample/`. The three map
areas are a diagram. No Durham connection or private data is needed.

The sample contains nine comparisons across three households and two
matching bills. Household B starts with two affordable homes. Set the
tax increase to 15% to lose one, then return to 0% to restore it.
[GitHub Actions](.github/workflows/sample.yml) runs the tests, sample
build and report render on pushes and pull requests.

## Rebuild the full study

Restore the packages as above. The full workflow also needs Pandoc for the
standalone map. Run this command from the project root.

```sh
Rscript run_analysis.R --full
```

Each full run prints the tax year, comparable bill count and share of
retained sales, or marks the results as assessment-based estimates only.
It writes the same figures to [tax coverage](outputs/tax-coverage.csv).

The workflow reuses cached inputs in `data/raw/`, downloads missing county, city
and Census files, then rebuilds `data/processed/`, the tables, chart and
map. It replaces previous full results. To supply the billing file by hand,
download the [2026 county CSV](https://dconc.gov/Tax-Administration1/Documents/2026_real_property_db_with_bill_amount.csv)
to `data/raw/2026_real_property_db_with_bill_amount.csv` without opening it
in a spreadsheet. Keep raw files and processed records out of Git. The
original analysis used the August 10, 2026 file.

Live sources may change. Compare `data/raw/parcel_query.csv` with the
[original query](docs/parcel-query.csv) and follow the [source and manual review notes](docs/sources.md)
for changed deeds, districts and boundary cases. Check the narrative and
published numbers before rendering the full brief for a different snapshot.

If the CSV is unavailable or the shared parcel key cannot be verified, run

```sh
Rscript run_analysis.R --full --no-bills
```

This skips the CSV and any old bill lookup. It marks the bulk matches
unresolved and the bill comparison unavailable. Verified parcel assessments
and district rates still determine buyer costs. Sales with extra lots or
missing estimates stay out of affordability counts. Check the [20 sales](docs/sale-review.csv)
manually in the county lookup and report [bill decisions](docs/bill-review.csv)
separately. Use this run's coverage and tax summary CSVs. The published
policy brief describes the original matched study. If the sale fields
themselves are unreliable, request a dated sales extract and use `--sample`
while waiting.

## Optional follow-up research

Open the [follow-up report](reports/follow-up.html) for renter estimates,
the fictional $3 million allocation and the rent-versus-buy comparison.
After a full study run, rebuild the research from the project root.

```sh
Rscript run_research.R
quarto render reports/follow-up.qmd
```

The first research run downloads the [2024 ACS one-year housing file](https://www.census.gov/programs-surveys/acs/microdata/access.2024.html)
and [2024 TIGER/Line](https://www.census.gov/geographies/mapping-files/time-series/geo/tiger-line-file.2024.html)
place and PUMA boundaries for North Carolina. No API key is needed.
The archives stay in `data/raw/`. Only aggregate renter counts go to
[research outputs](outputs/research/). The renter scenarios use the current
full run's sales and tax estimates. Repeat the research after changing them.

To rebuild only the fictional allocations and wealth comparisons offline,
run `Rscript run_research.R --fictional`. This leaves the renter results
unchanged. See the [fictional assignments](outputs/research/assignments.csv),
[allocation totals by income](outputs/research/allocations.csv),
[wealth assumptions](config/wealth.csv) and [move-date balances](outputs/research/wealth.csv).
Rates in the assumptions file are annual decimals, except selling costs,
which are a fraction of the sale price. The housing wealth comparison is
separate from the loan-only example. Review the narrative when changing inputs.

## Read the policy brief

Open the [standalone HTML brief](reports/policy-brief.html) or the
[three-page print copy](reports/policy-brief.pdf). Both include the map,
comparison chart and six research answers.

With the prepared data and charts in place, rebuild the HTML from the
project root with `quarto render reports/policy-brief.qmd`. The
[Quarto source](reports/policy-brief.qmd) uses the saved summaries and
the local sale, tract and boundary files. To refresh the PDF, print
the rendered HTML on US Letter paper with browser headers and footers off.

## Use the calculator

The starting values are household B, a $320,000 purchase with closing
costs, five years of occupancy and a 0% tax increase. The demo uses the
fictional $500,000 assessment from sale S002 so a 15% tax increase changes
the outcome. The full study example uses a $320,000 assessment. Changing the price
or assessment affects the example only. The years slider changes the
estimated city balance at move-out. The tax selector recalculates both
the example and map, comparing homes lost with the same household at 0%.

## Explore the results

For the standalone version, open the [interactive map](outputs/affordability-map.html) in a browser.
It works offline and starts with household B at the 2026 baseline. Choose
A, B or C, then select a tract to see the recorded sales and both
affordability shares. The property tax selector updates lost homes in
the popup and citywide table. The [comparison chart](outputs/household-comparison.png)
shows all three households at baseline.

See the [map checks](docs/sources.md#map-and-household-chart).

## Configuration

- [Program rules](config/rules.csv) use [Durham's income table](https://www.durhamnc.gov/4609/Down-Payment-Assistance-Program)
  and the [FY2026 HUD HOME limits](https://www.huduser.gov/portal/datasets/home-datasets/files/HOME_IncomeLmts_State_NC_2026.pdf#page=1)
  effective June 1, 2026. Other rules use the [Durham underwriting guidelines](https://www.durhamnc.gov/DocumentCenter/View/69384/DPA-Program-Policy-and-Underwriting-Guidelines-Rev-41626)
  revised April 16, 2026.
- [Cost assumptions](config/costs.csv) use the December 21, 2026 project
  proposal. Edit this file to try different mortgage rates or ownership costs.

Both files store rates as decimals. For example, `0.065` means 6.5%.

## Compare the purchase options

After assigning tracts, run `source("prepare_scenarios.R")` to rebuild the
closing worksheet, tax checks and paired results. The [outcome counts](outputs/purchase-outcomes.csv)
summarize the three [households](config/scenarios.csv). Open
`data/processed/purchase_scenarios.csv` for the cash, monthly payment,
remaining budget and failed checks for each household and sale.
The [calculation notes](docs/sources.md#paired-purchase-scenarios) explain
how missing taxes and purchases with extra lots are handled.

Run `source("prepare_summary.R")` to rebuild the [city results](outputs/affordability-city.csv),
[tract results](outputs/affordability-tracts.csv) and [city bill counts](outputs/city-bill-coverage.csv).
The [summary notes](docs/sources.md#change-in-affordable-homes) explain
the sales included in each percentage and how to read the gain.

## Test alternative assumptions

Run `source("prepare_sensitivity.R")` after preparing the purchase scenarios.
Each [alternative](config/alternatives.csv) changes one baseline setting.
See the [household results](outputs/sensitivity-households.csv),
[changes between categories](outputs/sensitivity-transitions.csv) and
[tract results](outputs/sensitivity-tracts.csv). The [sensitivity notes](docs/sources.md#sensitivity-analysis)
explain the 2026 scenarios and the percentage of affordable homes lost.

The [five worked examples](docs/affordability-examples.md) show how cash,
debt, the award cap, the price ceiling and property taxes can change a
household's result. Each example includes the inputs and monthly calculation.
