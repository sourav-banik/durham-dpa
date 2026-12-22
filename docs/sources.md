# Durham parcel and billing records

Retrieved both sources on December 21, 2026 (Durham local time).

## Parcel inspection

[Durham County Parcels_NEW, layer 0](https://services2.arcgis.com/G5vR3cOjh6g2Ed8E/arcgis/rest/services/Parcels_NEW/FeatureServer/0)
returned 7,968 candidate records. We inspected the first 100 in ascending
`OBJECTID_1` order. This ordered sample is for checking fields and geometry.
It cannot estimate citywide affordability.

- The query used `CITY = 'DURHAM'`, `LAND_CLASS = 'RES/ 1-FAMILY'`,
  positive `PKG_SALE_PRICE` and `PKG_SALE_DATE` from January 1, 2024 through
  November 30, 2026. No price ceiling was applied. City boundaries still need a spatial check.
- We also requested `REID`, `PIN`, `PIN_EXT`, `TOTAL_PROP_VALUE`,
  `TOTAL_BLDG_VALUE_ASSESSED`, `DEED_BOOK`, `DEED_PAGE` and geometry.
  All 100 polygons were valid and nonempty in North Carolina State Plane
  coordinates (ESRI 102719, US survey feet). Dates were read in UTC.
- Prices ranged from $6,500 to $1,700,000. Two rows repeated an earlier
  deed book and page. Low prices and shared deeds need review before counting sales.

## County billing file

The county describes its [Real Property Database](https://dconc.gov/Tax-Administration/Real-Property/Real-Property-Database)
as a static billing file. The [2026 CSV](https://dconc.gov/Tax-Administration1/Documents/2026_real_property_db_with_bill_amount.csv)
had an HTTP `Last-Modified` date of **August 10, 2026 at 11:13:46 UTC**.
It contains 132,648 rows, 57 columns and one tax year. The latest
`PKG_SALE_DATE` is July 31, 2026. The file has no separate snapshot date column.

### Columns and units

| Purpose | Exact CSV headers | Units or interpretation |
|---|---|---|
| Tax year and status | `YEAR`, `IS_PENDING` | Four-digit year and Y/N flag |
| Property identifiers | `REID`, `PIN`, `PIN_EXT` | Text of 6, 10 and 3 digits respectively. Preserve leading zeros. |
| Assessments | `TOTAL_LAND_VALUE_ASSESSED`, `TOTAL_BLDG_VALUE_ASSESSED`, `TOTAL_PROP_VALUE` | USD for land, buildings and reported property total. Exemptions and deferrals can affect the total. |
| Other valuations | `LAND_USE_VALUE`, `TOTAL_OBLDG_VALUE` | USD |
| Deferrals | `USE_VALUE_DEFERRED`, `HISTORIC_VALUE_DEFERRED`, `TOTAL_DEFERRED_VALUE` | USD of deferred value |
| Exemptions | `OTHER_EXMPT`, `EXEMPTION_DESC` | Exempt value in USD and description |
| Districts | `CITY`, `FIRE_DISTRICT`, `SPEC_DIST` | Municipality, fire district and special district names |
| District shares | `CITY_PCNT`, `FIRE_PCNT`, `SPEC_DIST_PCNT` | Percent, with 100 meaning 100%. Multiple names and shares may appear as comma-separated lists. |
| Original bill | `ORIGINAL_BILL_AMOUNT` | USD for the tax year, including cents |
| Sales | `PKG_SALE_DATE`, `PKG_SALE_PRICE`, `LAND_SALE_DATE`, `LAND_SALE_PRICE` | Dates in YYYY/MM/DD and prices in USD. Keep land sales separate. |
| Deeds and plats | `DEED_DATE`, `DEED_BOOK`, `DEED_PAGE`, `PLAT_BOOK`, `PLAT_PAGE`, `REVENUE_STAMPS` | Date in YYYY/MM/DD, book and page identifiers, and deed stamps in USD |
| Classification | `PROPERTY_DESCR`, `VCS`, `PROPERTY_CLASS`, `LAND_CLASS`, `ZONING`, `ETJ`, `NEIGHBORHOOD` | Descriptions and codes |
| Area | `CALCULATED_ACRES`, `HEATED_AREA`, `GROSS_LEASABLE_AREA` | Land in acres. Building areas appear to use square feet, unverified. |
| Building counts | `Number_of_Buildings`, `Total_Bedrooms`, `Total_Bathrooms`, `Total_Half_Bathrooms` | Counts |
| Location fields excluded | `LOCATION_ADDR`, `PHYADDR_CITY`, `PHYADDR_STATE`, `PHYADDR_ZIP` | Text |
| Owner and mailing fields excluded | `PROPERTY_OWNER`, `OWNER_MAIL_1`, `OWNER_MAIL_2`, `OWNER_MAIL_CITY`, `OWNER_MAIL_STATE`, `OWNER_MAIL_ZIP` | Text |

The header repeats `GROSS_LEASABLE_AREA` at positions 45 and 54. The default
`readr` names are `GROSS_LEASABLE_AREA...45` and `GROSS_LEASABLE_AREA...54`.
The working data uses an explicit list of 22 columns and treats blanks and
literal `NULL` values as missing.

### Limits of the billing data

- The CSV gives no separate property tax, district tax amount, tax rate,
  fee breakdown or current balance. The original bill alone cannot show how
  much was tax or fees. District percentages are allocation shares.
- All 1,058 pending rows lack assessment totals. Of these, 510 still have
  positive bills. Keep missing assessments distinct from zero.
- Both package sale fields are missing on 63,760 rows. Another 13,115
  rows show a zero price.
- `REID` was unique in this file. There were 128,299 distinct `PIN` values.
  Even with `PIN_EXT`, two rows repeated a pair, and 436 extensions were
  missing. Treat these identifiers as candidate keys and recheck each extract.

## Sale verification

Each sampled parcel had one billing row with the same `REID`, `PIN` and
`PIN_EXT`. Sale dates and prices matched for 78 parcels. Of these, 77 also
matched on deed book and page. The billing file had 14 missing sale pairs
and eight older sales. All eight newer ArcGIS sales occurred after July 31.
Keep those differences visible when checking the full sample.

The first five parcels with both sale fields available in both files matched
on all three identifiers, deed references, dates and prices. This compares two
county datasets. It does not establish whether each transfer was an arm's-length sale.

| REID | PIN | Deed book / page | Sale date | Sale price |
|---|---|---|---|---:|
| 100050 | 0822533761 | 010045 / 00921 | 2024-01-31 | $425,000 |
| 100069 | 0822535530 | 010252 / 00638 | 2025-02-07 | $425,000 |
| 100092 | 0822531357 | 010180 / 00258 | 2024-09-30 | $350,000 |
| 100100 | 0822436713 | 010227 / 00452 | 2024-12-19 | $285,000 |
| 100200 | 0822429876 | 010119 / 00272 | 2024-06-12 | $1,000,000 |

![Five parcel outlines at a common scale](../outputs/parcel-check.png)

## Reproduce the inspection

The first 100 qualifying rows in the ordered study snapshot reproduce the
original inspection. After a full run, check them from the project root.

```r
source("R/fetch.R")
source("R/billing.R")

if (!file.exists(billing_path)) download_billing()
names(readr::read_csv(billing_path, n_max = 0))
billing <- read_billing()

parcels <- readRDS("data/raw/parcels_study.rds")
parcels <- head(subset(parcels, CITY == "DURHAM" & LAND_CLASS == "RES/ 1-FAMILY" &
                         PKG_SALE_PRICE > 0), 100)
checks <- check_parcel_sales(parcels, billing)
table(checks$deed_match, checks$sale_match, useNA = "ifany")

five <- head(checks[!is.na(checks$sale_match), ], 5)
stopifnot(five$deed_match, five$sale_match)
plot_parcels(parcels[match(five$OBJECTID_1, parcels$OBJECTID_1), ])
```

## Review of 20 sale deeds and 26 bills

On December 21, 2026, I checked 20 distinct sales from the 100 parcels.
I chose six from 2024, seven from 2025 and seven from 2026, including the
lowest and highest prices, both repeated deeds, and sales after the billing
file cutoff. This targeted sample cannot estimate a countywide error rate.

- [Sale decisions](sale-review.csv) has one row per sale. `REID` identifies
  the selected property. `sale_decision` and `bill_comparable` are separate.
- [Bill checks](bill-review.csv) lists the 20 selected properties and six
  associated properties. Join `case_reid` to the sale table's `REID`.
  Each row shows its own parcel, bill and sale allocation. Keep identifiers,
  books and pages as text to preserve leading zeros.

### Sale decisions

For each REID, I opened the [county property search](https://taxcama.dconc.gov/camapwa/)
and matched the ArcGIS price and date to the **Deeds** history. I searched
the resulting book and page in the [Register of Deeds](https://rodweb.dconc.gov/web/user/disclaimer)
and compared recording dates and indexed parcels or legal descriptions with
the county parcel records. I also searched the entire layer by deed without
the city or property-class filters and checked the related histories.
An indexed legal description can cover parts of several platted lots.
The count here refers to distinct tax properties supported by the records.

All 20 price and date pairs matched the histories. **Use 15** for the initial
single-home analysis, **exclude three** package sales and **hold two** for
review. A usable record still needs the later geographic and property checks.
These checks cannot establish arm's-length terms for every transfer.

| Sale book / page | Tax properties | Sum of allocated prices | Decision and evidence |
|---|---:|---:|---|
| 010346 / 00394 | 3 | $1,475,000 | Exclude. The register lists 193682 for one tract. The county histories show 103682 alongside 100063 and 100067. Searching 193682 returned zero records and no billing row. Leave the discrepancy unresolved. |
| 010346 / 00403 | 2 | $825,000 | Exclude. Both 100070 and 100159 show $412,500. |
| 010378 / 00701 | 4 | $1,515,000 | Exclude. The register lists four tracts. Only 100661 and 100838 appeared in the 100 rows. The other two were 103687 and 105305. |
| 010619 / 00189 | 1 | $166,500 | Hold. REID 101002 also transferred for $117,500 on the same day under 010619 / 00186. The data cannot establish which sale represents an ordinary purchase. |
| 010655 / 00313 | 1 | $6,500 | Hold. The price matches the history, but the taxable value is $635,940. The index alone does not establish a market sale of the whole home. |

Three selected parcels had a newer deed than the one recording the price.
For 100063 and 100070, the July 15 sales preceded $0 transfers on July 16.
For 100791, the $445,000 sale on 010179 / 00636 preceded two $0 transfers.
Use the sale deed for grouping. For 100243 the register cites 18/431 and
the billing description cites 5A/41. Both identify lot 15, block 9, and
the sale history, date, price and single-property deed reference agree.

### Bill decisions

I matched each candidate by `REID`, confirmed `PIN` and `PIN_EXT` against
ArcGIS, and compared the property summary's PIN after removing hyphens.
All 26 had a unique billing row. All showed tax year **2026**, Durham city
and Capital Finance at 100%, no fire district, no pending assessment,
no exemption and no deferred value. The taxable totals agreed. For 100349,
100063, 100661, 101525 and 101606 the difference between the CSV building
assessment and the building value on the property summary equaled
`TOTAL_OBLDG_VALUE` exactly.

In [Tax Bill Search](https://property.spatialest.com/nc/durham-tax/#/),
I searched each REID and opened **Transaction History → 2026 → View Bill**.
Each bill listed one parcel, with the same taxable value and assessed amount
as the CSV. **All 26 bills are comparable for 2026**, including the separate
bills on shared deeds. The bill check uses the original assessment before
payments. It does not estimate charges in the year of sale.

For the 20 selected properties, the CSV sale fields agreed in 12 cases,
were missing in six and showed older sales in two. These gaps did not
prevent property matches. The 2026 tax lookup and property histories
supplied separate evidence for the two decisions.

Use `REID` as a candidate within this extract and verify identifiers, year,
district and taxable value before accepting additional matches. All sampled
properties share one district combination. Split districts, exemptions and
multi-parcel bills remain untested. The dated sample supports using
`PKG_SALE_DATE` and `PKG_SALE_PRICE` with deed review. It does not provide
a complete sales history.

## Full study download and 2026 billing lookup

The [saved query](parcel-query.csv) selected every parcel with a package
sale date from January 1, 2024 through November 30, 2026. It applied no
price, property class or city filter. The service returned nine batches
ordered by `OBJECTID_1`, eight of 2,000 and one of 1,834.

The service count before and after the download was **17,834**. The layer's
last edit stayed at December 21, 2026, 09:34:38.347 UTC. The download
finished on December 21 in Durham (December 22, 01:03:25 UTC). All 17,834
IDs were distinct and strictly increasing. The row-level `AUT_SNAPSHOT_DATE`
varies by parcel, so the download check uses the layer's edit timestamp.

| Sale year | Records | Above $400,000 |
|---|---:|---:|
| 2024 | 5,524 | 2,823 |
| 2025 | 6,367 | 3,093 |
| 2026 through November | 5,943 | 2,567 |
| Total | 17,834 | 8,483 |

The earliest returned sale was January 2, 2024 and the latest was
November 30, 2026. The raw download retains 1,796 zero prices for cleaning.

### Billing keys

All 132,648 rows had `YEAR = 2026`. [Key counts](../outputs/billing-keys-2026.csv)
use text identifiers. A unique key occurs once. A repeated key occurs two or
more times. Missing rows are excluded from both counts.

| Key | Missing rows | Unique keys | Repeated keys | Rows with repeated keys |
|---|---:|---:|---:|---:|
| REID | 0 | 132,648 | 0 | 0 |
| PIN | 0 | 127,856 | 443 | 4,792 |
| PIN and extension | 436 | 132,208 | 2 | 4 |

The two repeated PIN and extension pairs were `0758357359 / 000` and
`0833558198 / 000`. Each pair had different REIDs and assessments, with
one zero bill and one positive bill. All four rows went to review.
No amounts were added together. If a REID repeats within a year, all its
rows go to review. A different tax year is handled separately.

### Results

The county screen retained 118,043 bills and flagged 14,605 for review.
It checks identifiers, assessment status, district shares, exemptions,
deferrals and positive amounts. For City of Durham records I also checked
the [2026 county tax schedule](https://dconc.gov/Tax-Administration/Payment-Options-and-Collections/Tax-Rates1)
at $1.0163 per $100, or $1.0863 in the business improvement district.
I allowed two cents for rounding. Other municipalities and fire districts
did not receive this rate check. The original amounts remain unchanged.

The study lookup contains **17,043 distinct REIDs** with one 2026 record
each. Each match agrees on PIN, extension, city, fire and special district
names and shares, total value and building assessment. These are automated
record checks. Only the 26 bills above received individual manual checks.
The lookup covers the whole date extract before geographic and sale filters.

The other **791 parcels** remain in the raw data. Each has one primary
review reason, with identifier problems taking priority.

| Reason | Parcels |
|---|---:|
| No 2026 billing row | 38 |
| Incomplete PIN or extension | 41 |
| Repeated PIN and extension | 2 |
| Pending or missing assessment | 102 |
| Exemption or deferral | 201 |
| Nonpositive assessment | 2 |
| Missing or zero bill | 170 |
| Split district | 18 |
| Durham bill outside the rounding allowance | 206 |
| City mismatch | 1 |
| Total property value mismatch | 10 |

### Rebuild the lookup

The sales stage reads the August 10 billing file once, builds the lookup
in memory and saves study-specific exceptions to
`data/processed/study_bill_review_2026.csv`. It uses the same year's
assessments for companion lots. Run `Rscript run_analysis.R --full` to
rebuild the lookup and all downstream results.

## Sales cleaning and bill coverage

The [decision counts](../outputs/sale-decisions.csv) reconcile to all 17,834
downloaded rows. I retained **8,348 sales**, excluded **8,825 records** and
left **661 unresolved**. These are county records before the city boundary
check. They include 5,161 purchases above $400,000.

### Sale decisions

The audit preserves each `OBJECTID_1` and all flags. Counts use the first
applicable reason. For example, 1,786 rows have a vacant land class, but
59 of those already count under nonpositive prices. The first release keeps
`RES/ 1-FAMILY`. There were no repeated sale IDs with the same price.
The stable ID uses REID, sale date, sale deed book and page.

I checked [Parcels_NEW](https://services2.arcgis.com/G5vR3cOjh6g2Ed8E/arcgis/rest/services/Parcels_NEW/FeatureServer/0)
again on the same layer revision. The supplemental index covers 29,048 rows
with either a deed date on or after January 1, 2024 or a sale in the study
period. This captures companion lots outside the original extract.
Of 9,057 positive-price single-family rows, 161 had shared references across
116 deeds. A newer deed can replace the sale deed in the parcel layer.
The [original review](sale-review.csv) and [additional decisions](transfer-review.csv)
apply only when REID, date and price agree.

For shared deeds, the automatic check requires one assessed house and only
unbuilt vacant lots alongside it. Use each parcel's same-day package price,
or its same-day land price when there is no positive package price. Count
each allocation once. Check the sum against the deed's revenue stamps using
the [North Carolina excise tax schedule](https://ncleg.gov/EnactedLegislation/Statutes/HTML/BySection/Chapter_105/GS_105-228.30.html).
Stamps are a cross-check only. They cannot establish the exact price or
whether a transaction was at arm's length.

- 60 sales combined complete allocations. One additional reviewed sale
  included an unbuilt parcel with a zero allocation. Each has one home row.
  Use `sale_price` for the purchase and `PKG_SALE_PRICE` for the original
  parcel allocation. Seven combined prices crossed the $400,000 ceiling.
- I checked 21 [county property histories](https://taxcama.dconc.gov/camapwa/),
  including both parcels for six combined sales. For example, deed
  010231 / 00377 allocated $230,000 to each of REIDs 123971 and 209887.
  Only 123971 had a building. The recorded purchase totals $460,000.
- Three $1 quitclaim transfers were excluded. REID 186226 remains on hold
  because a second deed on the same day recorded $485,000. I used prices
  below $50,000 or below 25% of assessed value as review flags. These are
  research choices. A zero building assessment also triggers review, since
  it may predate construction. The records cannot identify every related-party transfer.

### Billing join

The [pre-join count](../outputs/sales-before-billing.csv) and the saved
sale IDs were checked against the result of the REID left join. All 8,348
IDs stayed in the same order. The [bill coverage report](../outputs/bill-coverage.csv)
uses all retained sales as the denominator.

| Bill status | Sales | Interpretation |
|---|---:|---|
| Comparable | 8,107 | One verified 2026 bill covers the sale. |
| Matched but unsuitable | 212 | The bill failed a comparability check or covers only one lot in a larger purchase. |
| Unmatched | 23 | No 2026 billing row was found. |
| Unresolved | 6 | One incomplete PIN and five assessment mismatches require review. |

Comparable coverage is **97.11%**. Only comparable rows carry `bill_amount`.
Missing keys cannot match, and repeated bill candidates yield one unresolved
sale with no amount. The raw bills and review reasons remain available.

### Rebuild the sales files

Use the saved parcel and billing files above. To create a missing deed index,
the live layer must still match the saved query's edit timestamp. If the
layer has changed, refresh both parcel extracts and rerun the billing checks
together before cleaning.

Run `source("prepare_sales.R")` to repeat the sales stage. The
[pre-join counts](../outputs/sales-before-billing.csv) and local
`data/processed/sale_audit.csv` record the cleaning decisions.
`data/processed/sales.rds` keeps parcel geometry, the bill check and the
monthly tax estimate for each retained sale.

## City limits and census tracts

The study uses one 2026 map for all sale dates. The study area is the part
of Durham County inside the mapped City of Durham. This is a research
boundary. It cannot establish the legal city limits on a historical sale date.

- Downloaded the [Durham city boundary](https://services2.arcgis.com/G5vR3cOjh6g2Ed8E/ArcGIS/rest/services/CoD_Boundary/FeatureServer/1)
  on December 21, 2026. The service reported a last edit that day. The
  GeoJSON had invalid nested rings. Rebuilding them with
  `sf::st_make_valid()` using `valid_linework` recovered the published
  `Shape__Area` to within one square foot.
- Downloaded the [2026 Census TIGER/Line North Carolina tracts](https://www2.census.gov/geo/tiger/TIGER2026/TRACT/tl_2026_37_tract.zip)
  the same day. Kept the 68 Durham County polygons (`COUNTYFP = 063`)
  and stored the 11-digit `GEOID` as text.
- Projected all geometry to NAD83 / North Carolina (EPSG 2264, US survey
  feet). Each sale starts with an interior point from `sf::st_point_on_surface()`
  on the home parcel. A point must be strictly inside the city and exactly
  one county tract to qualify.

### Boundary review

The local log `data/processed/boundary_review.csv` covers 216 sales.
Of these, 199 parcels touched or crossed a city line and 17 touched or
crossed a tract line, including the county edge. Seven met two county tracts.
For the five retained, the largest mapped building confirmed the initial tract.
Two points had no county tract match. Both were outside the city.

The review compared the parcel's city share and candidate tracts with
[Durham address points](https://services2.arcgis.com/G5vR3cOjh6g2Ed8E/ArcGIS/rest/services/Active_Addresses/FeatureServer/0)
and [building footprints](https://webgis.durhamnc.gov/server/rest/services/PublicWorksServices/DurhamGISReferenceLayers/MapServer/104)
retrieved on December 21, 2026. Address and building points were checked
against their own parcels. Footprints were available for 124 cases.

Seven parcels marked `DURHAM` had initial points outside the city.
All seven were split by the city line. The [first five aerial views](../outputs/boundary-check.png)
and [next five](../outputs/boundary-check-2.png) show these conflicts and
three other boundary checks over [Durham's 2025 imagery](https://webgis2.durhamnc.gov/server/rest/services/Rasters/Ortho2025/MapServer).
The [visual review notes](boundary-review.csv) record each decision.

- For REID 232714 the initial point was in the backyard. The house lay
  fully inside Durham and the address point agreed. The green square marks
  the replacement point inside the main building.
- For REIDs 232517 and 237341 the address points were inside, but no
  footprint confirmed the house location. Both kept their original outside
  points and remain excluded with that uncertainty recorded.
- The four other conflicting parcels had outside address points as well.

The [row counts](../outputs/geography-counts.csv) show 8,348 sales before
and after tract assignment. Filtering removed 1,031 outside the city.
All 7,317 retained sales have distinct sale IDs and a single tract match
across 63 tracts. The point file is `data/processed/sales_with_tracts.rds`.
The original `sales.rds` keeps all parcel polygons and billing decisions.

### Rebuild the geographic files

Run `source("prepare_geography.R")` offline with the cached layers and
images. To refresh from the live services, use the commands below. Recheck
the review notes and layer dates if the inputs change.

```r
source("R/geography.R")
download_boundaries()
sales <- sf::st_transform(readRDS("data/processed/sales.rds"), 2264)
layers <- read_boundaries()
checks <- boundary_checks(sales, layers$city, layers$tracts)
download_boundary_evidence(checks$REID[checks$review])
notes <- readr::read_csv("docs/boundary-review.csv", col_types = readr::cols(.default = "c"))
download_aerials(sales, notes$REID)
source("prepare_geography.R")
```

## Monthly costs and 2026 property taxes

Run `source("prepare_scenarios.R")` from the project root to rebuild the
[closing worksheet](../outputs/closing-worksheet.csv) and tax checks offline.
The example uses household B, a $320,000 price and a separate $320,000
assessment. Buyer cash covers fees first. Assistance covers any remaining
fees, then both sources contribute to the price. The assumed 5% minimum
applies to the total paid toward the price. The unassisted payment is
hypothetical because the buyer falls $9,600 short.

Monthly costs include principal and interest, estimated tax, homeowners
insurance, mortgage insurance and dues. The [cost assumptions](../config/costs.csv)
apply annual mortgage insurance of 0.5% of the initial loan when the first
mortgage exceeds 80% of the price. The original $304,000 and $224,000
comparison stays in its [separate mortgage test](../tests/testthat/test-mortgage.R).

### Annual bill comparison

The [2026 county schedule](https://dconc.gov/Tax-Administration/Payment-Options-and-Collections/Tax-Rates1)
gives $1.0163 per $100 of assessment inside Durham and $1.0863 in the
business improvement district. The estimate uses `TOTAL_PROP_VALUE` and
the combined rate for `SPEC_DIST`. Round the annual estimate to cents,
then divide by 12 for the monthly charge. Only the estimate enters the payment.

Of 7,317 retained sales, 7,107 had comparable 2026 bills, including one in
the business improvement district. The [median absolute difference](../outputs/property-tax-summary.csv)
was **$0.00 per year**. There were 4,728 exact matches and 2,379 one-cent
differences. The local file `data/processed/property_tax_checks_2026.csv`
records the estimate minus the original annual bill for every comparison.

The [five largest differences](../outputs/property-tax-review.csv) break
ties by ascending REID. For all five, rounding county operating, capital
finance and city taxes individually before summing reproduced the bill
exactly. This is consistent with rounding. The billing CSV does not show
the individual levies.

### Effect of the earlier bill screen

Step 8 already flagged differences over two cents. The median therefore
describes a screened group. I separately rechecked the 64 retained sales
flagged for their bill amount against the original 2026 file using
`study_bills()`. REID 148704 had a different assessment. The other 63
passed the parcel and district checks. Including those 63 as a sensitivity
check left the median at $0.00 and raised the maximum gap to $5,027.26.

| Flagged REID | Estimate | Original bill | Annual difference |
|---|---:|---:|---:|
| 135032 | $10,054.51 | $5,027.25 | $5,027.26 |
| 202179 | $8,085.73 | $4,042.86 | $4,042.87 |
| 238330 | $6,100.67 | $3,050.34 | $3,050.33 |
| 198698 | $5,280.18 | $2,640.08 | $2,640.10 |
| 234240 | $5,109.85 | $2,554.93 | $2,554.92 |

These five bills are all about half the estimate. The extract does not
establish why. All 64 retain their original unsuitable status.

## Paired purchase scenarios

The same script uses the sales with assigned tracts and monthly taxes.
The local `data/processed/purchase_scenarios.rds`
and `.csv` files contain one row per household and sale ID. The
[outcome counts](../outputs/purchase-outcomes.csv) cover all 7,317 homes
for each household.

### One tax estimate per sale

Both options use the same assessment-based monthly tax. The bill match
status and original bill amount play no role in the payment calculation.
For six home parcels and one additional lot, the city and fire district
shares split the assessment. I weighted the combined district rates by
the recorded shares so the county portion enters once. The [2026 rates](https://dconc.gov/Tax-Administration/Payment-Options-and-Collections/Tax-Rates1)
per $100 for the fire districts were New Hope $0.6583, Lebanon $0.6711,
Durham County Fire & Rescue Service $0.6621 and Redwood $0.6724.

For 41 purchases covering multiple lots, the saved deed index identified
44 additional vacant lots. Each had one 2026 county assessment by REID.
I used the deed index for membership and the county file for each extra
lot's assessment and district shares. Six county deed references differed
from the parcel index, including five sales after the billing file cutoff.
These estimates assume the same REID still identifies the same lot.
The calculation sums annual parcel taxes before dividing by 12.

The 28 homes missing assessments remain in the files with `missing_tax`
set to true and the status `tax estimate unavailable`. Payments and budget
balances are missing for both options. Each of the other 7,289 homes gets
one of the three affordability outcomes per household.

### Reading a pair

- `cash_required` is the minimum buyer cash for fees and the assumed
  down payment after assistance. A positive award also requires the
  minimum buyer contribution. `cash_used` includes all buyer funds applied
  to fees and the price. The worksheet uses available cash above the minimum
  to reduce the first mortgage.
- `budget_left` is the smaller of the two monthly limits minus the payment.
  A negative amount is a monthly shortfall. The fee, down payment, housing
  limit and debt limit flags show which checks failed for each option.
- A purchase that passes without assistance takes priority. The assisted
  option requires a positive award and passing cash and payment checks.
  If no award is available, the assisted columns show the zero-award
  calculation. Price, income and contribution flags explain the lack of aid.
  These program checks do not disqualify the unassisted purchase.

## Change in affordable homes

Run `source("prepare_summary.R")` after preparing the paired results.
The [city summary](../outputs/affordability-city.csv) uses individual sales
across the full study area. Each usable sale counts once per household,
so tracts with more sales contribute more to the city percentages.

Both percentages use the same 7,289 sales. The first counts homes the
household can buy without assistance. The second counts homes affordable
under either option, counting each home once. The difference in the
unrounded percentages is `gain_pp`, in percentage points. For example,
household B can afford 319 homes without help and 1,741 with the option
of assistance. The additional 1,422 homes represent a 19.51 percentage
point gain.

The [tract summary](../outputs/affordability-tracts.csv) uses the same
calculation within each tract. Five of 68 tracts had no usable sales.
Their status is **No data** and their percentage fields are blank.
A zero gain in a tract with sales means assistance added no affordable homes.

### Sales included in the percentages

The [city bill counts](../outputs/city-bill-coverage.csv) count each retained
sale once across households. They cover 7,107 comparable bills, 182 matched
but unsuitable bills, 22 unmatched sales and 6 unresolved matches. These
sum to 7,317 retained sales after the city boundary check.

Missing assessments prevented tax estimates for 28 sales, including 6
with unsuitable bills, 21 unmatched sales and 1 unresolved match. These
remain in the retained counts and are excluded from both percentages.
Another 182 sales had enough assessment and district information to
estimate taxes despite lacking comparable bills. They remain in both
denominators.

## Sensitivity analysis

The baseline and 16 alternatives use the same sample of recorded sales.
Every run includes 7,317 sale IDs per household. The same 28 missing
assessments leave 7,289 usable sales. These are unweighted examples under
the 2026 tax schedule. The tax increases illustrate risk and are not forecasts.

Run `source("prepare_sensitivity.R")` after preparing the purchase scenarios. The
[run list](../config/alternatives.csv) follows Section 5 of the project
proposal. Every alternative starts from the baseline, including a 6.5%
mortgage rate, $80,000 award cap, $400,000 price ceiling and 0% tax increase.
The extra $100 is a monthly cost on both purchase options.

### Change in the number of affordable homes

The baseline includes homes affordable under either purchase option.
Each subsequent row shows how many homes each household gained or lost
compared with that baseline.

| Single change | A | B | C |
|---|---:|---:|---:|
| Baseline affordable homes | 979 | 1,741 | 2,659 |
| Mortgage rate 5.5% | +320 | +386 | +3 |
| Mortgage rate 7.5% | −230 | −349 | −219 |
| Additional $100 per month | −183 | −220 | −13 |
| Award cap $60,000 | −122 | −292 | −356 |
| Price ceiling $450,000 | 0 | 0 | +242 |
| One person | 0 | −1,422 | −2,340 |
| Two people | 0 | 0 | −2,340 |
| Four people | 0 | 0 | 0 |
| Cash $5,000 | −132 | −151 | −208 |
| Cash $25,000 | +131 | +135 | +1 |
| Other monthly debt $0 | 0 | 0 | 0 |
| Other monthly debt $900 | −581 | −647 | −86 |

The higher price ceiling added options only for C. For A and B, the
monthly payment still exceeded the budget on all 943 newly eligible
homes with tax estimates.
The lower cap reduced options for all three households. B and C exceed
the one-person income limit, and C exceeds the two-person limit. Each
of those profiles still qualifies for 319 unassisted purchases in the model.

The [household results](../outputs/sensitivity-households.csv) show the
settings, budget, income flag and results together. `still_above_budget`
counts homes where both payments exceeded the monthly budget in both the
baseline and the alternative. `out_of_reach` also includes cash failures.
The [transition counts](../outputs/sensitivity-transitions.csv) include
unchanged outcomes. For example, with $25,000 cash, B gains 135 homes and
can buy another 436 previously affordable homes without help.

### Property tax increases

Only the estimated monthly tax increases. Both financing options use
the same adjusted tax, rounded to cents. Each cell shows homes lost and
the percentage of the household's baseline affordable homes lost.

| Tax increase | A | B | C |
|---|---:|---:|---:|
| 0% | 0 (0%) | 0 (0%) | 0 (0%) |
| 5% | 23 (2.35%) | 37 (2.13%) | 1 (0.04%) |
| 10% | 49 (5.01%) | 78 (4.48%) | 3 (0.11%) |
| 15% | 67 (6.84%) | 107 (6.15%) | 4 (0.15%) |
| 20% | 93 (9.50%) | 134 (7.70%) | 6 (0.23%) |

The [tract results](../outputs/sensitivity-tracts.csv) use each household's
baseline affordable count in that tract as the denominator. `pct_lost`
is **Unavailable** when that count is zero. `sales_status` is **No data**
when there are no usable sales. To identify individual sales, filter
the local `data/processed/sensitivity.rds` by `run`, `household` and `lost`.

## Map and household chart

The [Leaflet map](../outputs/affordability-map.html) displays recorded sales
from January 2024 through November 2026. It clips the 68 tract polygons to
the Durham study area before joining the [household summaries](../outputs/affordability-tracts.csv)
by `GEOID`. The polygons use the same color scale for A, B and C. The
mapped share is additional affordable homes divided by usable sales.
The two tracts with 1–9 usable sales appear in amber with dashed borders.
Five tracts with no usable sales appear in gray.

The [ggplot2 chart](../outputs/household-comparison.png) compares citywide
shares for the 7,289 usable sales. The map colors and chart stay at baseline
when the user selects a property tax increase. The popup and table show
how many homes leave the original affordable set. These counts come from
the [tract sensitivity results](../outputs/sensitivity-tracts.csv).

### Popup checks

These values in the offline map matched the corresponding saved rows.

| Household | Tract | Recorded sales | Usable sales | Without help | With help available | Newly affordable |
|---|---|---:|---:|---:|---:|---:|
| B | 1.01 | 130 | 130 | 10.77% | 59.23% | 63 (48.46%) |
| C | 15.04 | 2 | 2 | 0.00% | 100.00% | 2 (100.00%) |
| A | 2 | 119 | 118 | 3.39% | 6.78% | 4 (3.39%) |

All three households showed zero lost homes in every tract with sales
at the 0% baseline. At a 10% increase, household B lost 1 of 77 homes
in tract 1.01 and 78 of 1,741 citywide.
