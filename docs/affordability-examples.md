# Five affordability changes, checked by hand

These five recorded Durham sales illustrate how one change can affect a
purchase. The households are examples. Each comparison starts from the
same baseline and changes only the input named in the heading. The sale
IDs link to the local Step 14 results in `data/processed/sensitivity.rds`.

## How to check the numbers

All amounts are in dollars. The three households each have three people,
so all three annual incomes pass the $91,550 limit. Each starts with
$16,000 in cash and $300 in other monthly debt.

| Household | Annual income | Income per month | 35% housing limit | 45% of income less debt | Monthly budget |
|---|---:|---:|---:|---:|---:|
| A | 60,000 | 5,000 | 1,750 | 1,950 | 1,750 |
| B | 72,000 | 6,000 | 2,100 | 2,400 | 2,100 |
| C | 90,000 | 7,500 | 2,625 | 3,075 | 2,625 |

1. **Check closing cash.** Fees are 3% of price. In every example the
   buyer covers the fees and contributes at least $1,000. All remaining
   cash and the entire award go toward the price. Together they must
   cover at least 5% of price. Without help, the award is zero.
2. **Find the first mortgage.** Subtract the buyer's cash left after fees
   and the award from the price. The award is the smaller of 25% of price
   and $80,000 for homes priced at or below $400,000. Cases 3 and 4
   change one of those limits.
3. **Calculate the monthly payment.** Multiply the mortgage by
   `0.00632068023493` for principal and interest (P&I). This is
   `r / (1 − (1 + r)^−360)` with `r = 0.065 / 12` for a 30-year fixed loan.
   If the loan exceeds 80% of price, mortgage insurance (MI) is
   `loan × 0.005 / 12` per month. Otherwise MI is zero.
4. **Add tax and insurance.** These five parcels all use the [standard
   2026 district rate](sources.md#annual-bill-comparison). Annual tax is
   `assessment / 100 × 1.0163`. Divide the annual amount by 12.
   Round annual tax, monthly tax, P&I and MI individually to cents.
   The monthly total is **P&I + MI + tax + $150 homeowners insurance**.
   Dues and other monthly housing costs are zero.
5. **Decide whether it fits.** The budget is the smaller of the two
   monthly limits. Left equals budget minus total. A purchase needs
   enough cash and a nonnegative amount left. Try without help first,
   then with an available award. Payments on failed options illustrate
   what the loan would cost.

## 1. More closing cash lets A buy without help

**Affordable only with help → affordable without help**

Sale `115990-2024-02-01-010047-00162` · Run `cash_25000`

Price **$220,000**. Assessment $195,074 gives $1,982.54 annual tax.
Fees are $6,600 and the minimum down payment is $11,000. The buyer
therefore needs $17,600 to close without help.

| Buyer cash | Award | Mortgage | P&I | MI | Tax | Total | Budget | Left |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 16,000 | 0 | 210,600 | 1,331.14 | 87.75 | 165.21 | 1,734.10 | 1,750 | +15.90 |
| 16,000 | 55,000 | 155,600 | 983.50 | 0 | 165.21 | 1,298.71 | 1,750 | +451.29 |
| 25,000 | 0 | 201,600 | 1,274.25 | 84.00 | 165.21 | 1,673.46 | 1,750 | +76.54 |
| 25,000 | 55,000 | 146,600 | 926.61 | 0 | 165.21 | 1,241.82 | 1,750 | +508.18 |

At $16,000, A has $9,400 after fees. The unassisted payment fits, but
the down payment is **$1,600 short**. The $55,000 award covers that gap.
At $25,000, A has $18,400 after fees and passes both tests without help.

## 2. Higher monthly debt reduces B's housing budget

**Affordable only with help → still out of reach**

Sale `126246-2025-04-22-010291-00339` · Run `debt_900`

Price **$320,000**. Assessment $324,112 gives $3,293.95 annual tax.
In both runs $16,000 cash less $9,600 fees leaves $6,400 for the price.
The $16,000 minimum down payment requires help. With the award the loan
is $320,000 − $6,400 − $80,000 = $233,600.

| Other debt | Award | Mortgage | P&I | MI | Tax | Total | Budget | Left |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 300 | 0 | 313,600 | 1,982.17 | 130.67 | 274.50 | 2,537.34 | 2,100 | −437.34 |
| 300 | 80,000 | 233,600 | 1,476.51 | 0 | 274.50 | 1,901.01 | 2,100 | +198.99 |
| 900 | 0 | 313,600 | 1,982.17 | 130.67 | 274.50 | 2,537.34 | 1,800 | −737.34 |
| 900 | 80,000 | 233,600 | 1,476.51 | 0 | 274.50 | 1,901.01 | 1,800 | −101.01 |

The housing limit stays at $2,100. The debt limit falls from
$2,700 − $300 = $2,400 to $2,700 − $900 = $1,800. That lower limit
now sets the budget. The same assisted payment exceeds it by **$101.01**.

## 3. A lower award cap adds mortgage insurance for C

**Affordable only with help → still out of reach**

Sale `178716-2025-06-30-010337-00316` · Run `cap_60000`

Price **$400,000**. Assessment $317,025 gives $3,221.93 annual tax.
In both runs $16,000 cash less $12,000 fees leaves $4,000. Either award
brings the down payment above $20,000. Without aid, C falls $16,000 short.

| Option | Award | Mortgage | P&I | MI | Tax | Total | Budget | Left |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Without help, both runs | 0 | 396,000 | 2,502.99 | 165.00 | 268.49 | 3,086.48 | 2,625 | −461.48 |
| Original cap | 80,000 | 316,000 | 1,997.33 | 0 | 268.49 | 2,415.82 | 2,625 | +209.18 |
| Lower cap | 60,000 | 336,000 | 2,123.75 | 140.00 | 268.49 | 2,682.24 | 2,625 | −57.24 |

The maximum loan without MI is 80% × $400,000 = $320,000.
Reducing the award raises the loan from 79% to 84% of price. P&I rises
$126.42 and MI adds $140. The **$266.42 monthly increase** exceeds
C's original $209.18 margin.

## 4. A higher price ceiling makes a home affordable for C

**Still out of reach → affordable only with help**

Sale `183918-2025-10-16-010404-00692` · Run `ceiling_450000`

Price **$410,000**. Assessment $459,007 gives $4,664.89 annual tax.
In both runs $16,000 cash less $12,300 fees leaves $3,700. The minimum
down payment is $20,500, leaving a $16,800 shortage without help.

| Option | Award | Mortgage | P&I | MI | Tax | Total | Budget | Left |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Without help, both runs | 0 | 406,300 | 2,568.09 | 169.29 | 388.74 | 3,276.12 | 2,625 | −651.12 |
| $450,000 ceiling with help | 80,000 | 326,300 | 2,062.44 | 0 | 388.74 | 2,601.18 | 2,625 | +23.82 |

The $400,000 ceiling blocks the original award. At the $450,000
ceiling, 25% of price is $102,500, so the unchanged cap gives C $80,000.
The resulting $83,700 down payment covers the minimum and pushes the
loan below the $328,000 MI threshold. C has **$23.82 left per month**.

## 5. A 10% property tax increase puts A over budget

**Affordable only with help → still out of reach**

Sale `125902-2025-12-23-010452-00998` · Run `tax_10pct`

Price **$300,000**. In both runs $16,000 cash less $9,000 fees leaves
$7,000 for the price. The $15,000 minimum down payment requires help.
The award is $75,000, leaving a $218,000 first mortgage.

| Tax change | Award | Mortgage | P&I | MI | Tax | Total | Budget | Left |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 0% | 0 | 293,000 | 1,851.96 | 122.08 | 205.60 | 2,329.64 | 1,750 | −579.64 |
| 0% | 75,000 | 218,000 | 1,377.91 | 0 | 205.60 | 1,733.51 | 1,750 | +16.49 |
| 10% | 0 | 293,000 | 1,851.96 | 122.08 | 226.16 | 2,350.20 | 1,750 | −600.20 |
| 10% | 75,000 | 218,000 | 1,377.91 | 0 | 226.16 | 1,754.07 | 1,750 | −4.07 |

The $242,762 assessment gives $2,467.19 annual tax, or $205.60 a month.
Only the monthly tax changes. Multiplying $205.60 by 1.10 gives $226.16.
The $20.56 increase uses up A's $16.49 margin and puts the payment
**$4.07 over budget**.

The assisted loan payment stays at $1,377.91. In both runs Durham
forgives $75,000 / 15 = $5,000 per completed year of occupancy. The
balance is $75,000 at month 11, $70,000 at month 12, $50,000 after
five years and zero after 15 years. Forgiveness adds no monthly charge.

## Verification

Independent calculations reproduced all five changes in the
[category transitions](../outputs/sensitivity-transitions.csv). For case 5,
both financing options increased by exactly $20.56. The loan principals,
P&I, insurance, cash and budgets stayed the same. The city balances matched
month by month from closing through month 192, including the year after
full forgiveness.
