# Order Return Risk Predictor 

Predict which e-commerce orders will be returned, before they are shipped,
so the riskiest orders can get a size-guide / confirmation prompt first.

**Author:** Isfaque Ansari — Data Analyst with 2 years of experience

## Problem

Returns are one of the most expensive parts of running a marketplace.
Every approved return costs  return shipping, handling and inspection,
plus a refund or replacement — and the customer experience of a return is
often the last thing a shopper remembers. In this data, 1,539 of 16,091
orders (9.6%) end in an approved return, 10.9% of delivered orders.
Fashion returns at 3x the rate of electronics, and size issues alone are
a third of all approved returns. If Noon can spot the riskiest orders at
checkout, it can intervene cheaply — a size check, a confirmation prompt —
instead of paying for the return later.

## Approach

1. Load and check 7 linked tables (customers, sellers, products, orders,
   order items, payments, returns) — shapes, missing values, duplicates,
   and join integrity.
2. EDA on where returns concentrate: category, price band, month, payment
   method, basket size, customer history.
3. Leakage-safe features: the target is an *approved* return; customer,
   category and seller history use only orders placed *before* the current
   one; actual delivery information is never used (it happens after the
   order, and the return happens after delivery).
4. Time-based split — train on orders before 1 Oct 2024 (10,653 orders),
   test on Oct–Dec 2024 (3,468 orders, the sale quarter).
5. Logistic Regression baseline, then LightGBM (default, then tuned).
6. SHAP explanations for the model and for three individual orders.
7. A cost model that prices two interventions, instead of assuming the
   model saves money.
8. Section 7 — operations angle for a dark-store Data Scientist: demand
   forecast, delivery time / late delivery, cost per order, and an ops
   KPI dashboard with the top two cities as dark-store proxies.

## Data

**Source:** ShopIN — Synthetic Indian E-Commerce Dataset, Kaggle
`josephbenofficial/shopin` —
https://www.kaggle.com/datasets/josephbenofficial/shopin
Licence: CC0 (public domain). Fully synthetic.

**Verified row counts (downloaded and counted 7 Dec 2026):**

| File | Rows |
|---|---|
| customers.csv | 6,000 |
| sellers.csv | 900 |
| products.csv | 1,500 |
| orders.csv | 16,091 |
| order_items.csv | 24,986 |
| payments.csv | 16,091 |
| returns.csv | 1,891 |

Date range: 1 Jan 2023 – 31 Dec 2024. Orders: 14,121 delivered, 452
cancelled, the rest shipped / invoiced / processing / approved /
unavailable. Payments: UPI 6,994, COD 2,722, EMI 1,734, Credit Card 1,607,
Debit Card 1,265, NetBanking 1,067, Wallet 702.

**Important — this is NOT real Noon data.** Noon does not publish
order-level data, and scraped Noon data is product listings only (price,
seller), with no orders or returns. ShopIN is public synthetic data used
here as a stand-in for a Noon marketplace, and it is labelled that way in
the notebook, here, and in the business summary. The mapping is honest:
a multi-seller marketplace, COD common (16.9% of orders, as in the UAE),
an Oct–Nov sale spike (Diwali / Big Billion Days, the analogue of Noon's
White Friday), and the same categories Noon UAE sells. **Currency is INR
exactly as in the source data — it is not converted to AED.**

One gap in the source data: there is **no discount column**.
`payment_value` equals `order_value + freight_value` on every order, so
discount is zero everywhere and cannot be a feature. Price band is used
instead (checked in the notebook, Section 3).

## Key findings (EDA)

- **Overall approved return rate 9.6%** of all orders, **10.9% of
  delivered orders** (1,539 of 14,121).
- **Category is the biggest split.** Item return rate: fashion_women
  24.5%, fashion_men 23.2%, footwear 20.2%, electronics 8.5%,
  grocery_gourmet 0.8%, books 1.4%.
- **Size issue is the top reason:** 530 of 1,599 approved returns
  (33.1%), then Defective 422, Wrong item 233, Changed mind 212.
- **Returns take time:** median 9.1 days from delivery to return request,
  median 5.0 days from request to resolution. No return was requested
  before delivery.
- **The sale spike does not spike returns.** Oct–Nov hold 38.8% of all
  orders (about 3x a normal month) but return at 9.7% vs 9.5% in other
  months.
- **COD is not the problem.** COD returns at 9.1%, below the overall
  rate; EMI is highest at 11.1% (EMI orders are also the biggest, averaging
  about INR 50,807).
- **Price does not drive returns.** Return rate by price band (delivered
  orders): cheapest 20% 6.9%, 2nd 10.9%, 3rd 12.9%, 4th 12.4%, most
  expensive 20% 11.5%.
- **Bigger baskets return more:** 1 item 6.5% vs 3 items 17.5%.

## Section 7 — operations angle (dark-store Data Scientist)

- **Demand forecast:** seasonal naive forecasts Oct–Dec 2024 at **MAPE
  4.6%, WAPE 3.7%** (1,485 / 1,601 / 717 against actual 1,530 / 1,630 /
  789). A 3-month moving average fails badly (MAPE 56.1%) because it
  smooths away the sale spike. By category the same method gives MAPE
  4.4% (automotive) to 22.7% (fashion_men). Forward forecast Jan–Mar
  2025: 390 / 380 / 425 orders (1,195 total).
- **Delivery:** delivered orders take **7.45 days on average, 7.41
  median** (p10 2.31, p90 12.68, max 14.0), and **53.9% arrive after the
  estimated date** (7,611 of 14,121). Delivery does not drive returns:
  returned orders took 7.48 days vs 7.45 for non-returned, and late
  orders return at 10.8% vs 11.0% on time. Only 85 approved returns
  (5.3%) even state late delivery as the reason.
- **Cost per order:** fulfilment costs **INR 383 per delivered order on
  average** (freight INR 283 measured + INR 40 packaging + INR 60
  labour, both assumed — see below). Laptops INR 767, jewellery INR 656
  and mobiles INR 665 are dearest; grocery INR 284 and stationery INR
  283 cheapest. One item INR 284, two INR 463, three INR 648. If the
  assumed INR 100 is halved the mean is INR 333; if it is 1.5x, INR 433
  — the ranking does not change.
- **Stores (city proxies, not real dark stores):** DS-1 Delhi and DS-2
  Mumbai (1,474 orders each, tie broken by distinct customers, Delhi
  568 vs Mumbai 540) are almost identical — return rate 11.62% vs
  11.43%, mean lag 7.56 vs 7.59 days, late share 54.8% vs 55.8%,
  fulfilment cost INR 388 vs INR 380. City is not the lever; category
  is.

Cost-per-order assumptions are stated, not measured: packaging INR 40
and labour / picking / packing INR 60 per order. There is no packaging
or labour table in ShopIN. The DS-1 / DS-2 comparison is a
customer-city proxy — there is no dispatch-store ID, no stock table, no
packaging table and no worker table in this data, so safety stock,
packaging wastage, WMS inwarding and worker productivity are still not
built.

## Model results

Test period Oct–Dec 2024 (3,468 orders, 387 approved returns, base rate
11.2%), threshold 0.5:

| Model | ROC-AUC | PR-AUC | Precision | Recall | F1 | Flagged |
|---|---|---|---|---|---|---|
| Logistic Regression (baseline) | 0.684 | 0.212 | 0.196 | 0.600 | 0.295 | 1,186 |
| LightGBM (default) | 0.633 | 0.168 | 0.181 | 0.243 | 0.207 | 520 |
| **LightGBM (tuned, final)** | **0.687** | **0.213** | 0.192 | 0.615 | 0.292 | 1,241 |

The default LightGBM is *worse* than the logistic baseline — with only
1,153 positive examples in training, deep trees memorise noise. The tuned
model (200 trees, 7 leaves, min 200 orders per leaf, L2 = 10) is the final
model. Top SHAP drivers: number of distinct products, category past return
rate, average item price, freight value, order value.

Acting on the **riskiest 10%** of test orders captures **23.5% of all
returns** (91 of 387) at 26.3% precision — 2.36x the base rate. At the
riskiest 2%, precision is 33.3%.

## Business impact

Cost assumptions are stated, not measured (the data has no cost table):
one approved return costs its freight + INR 250 handling (average about
INR 589 in the test period); 40% of truly-returning flagged orders are
prevented; lost margin is 20% of order value on flagged good orders that
abandon.

- **Scenario A — phone verification call (INR 40 per flag, 5% abandon):
  loses money at every threshold** (e.g. −INR 128,972 at threshold 0.6).
  Do not roll out calls.
- **Scenario B — cheap in-app size-guide / confirmation prompt (INR 2 per
  flag, 1% abandon): pays.** Best at threshold 0.60: 822 orders flagged,
  170 of them actually returned, **net saving INR 11,421 in the 3-month
  test period** (about INR 45,684 annualised, rough — the test quarter
  includes the sale spike).

**Headline: acting on the top 10% riskiest orders captures 23.5% of
returns at a net saving of INR 10,971 in the test period (about INR 43,884
annualised, rough), with the cheap in-app prompt — while a manual
verification call loses money at every threshold.**

Sensitivity: at the recommended threshold the prompt pays at 40%
prevention (net INR 11,421) and at 60% (INR 31,598), but it loses money
if prevention falls to 25% (net −INR 3,712) — break-even is around 29%.
It also turns negative fast if the prompt annoys people: abandonment of
2% already loses INR 15,868, and 5% loses INR 97,736. So the prompt must
stay low-friction, and both rates need measuring in a real A/B test.
Full sensitivity tables are in the notebook, Section 6.

## Limitations

- Synthetic stand-in data, not real Noon data; amounts are INR, not AED.
- Cost assumptions (return cost, prevention rate, abandonment rate) are
  stated, not measured — see the sensitivity tables before quoting savings.
- No discount data, no address quality, no seller ratings in the source.
- Section 7 limits: the demand forecast has only 24 months of history
  and no trend or promo calendar. Cost per order uses INR 40 packaging +
  INR 60 labour per order as stated assumptions. DS-1 / DS-2 are
  customer-city proxies, not real dark stores — no dispatch-store ID, no
  stock, packaging or worker data, so safety stock, wastage and
  productivity are still not built.
- Test window is the sale quarter (Oct–Dec 2024), the hardest quarter.
- The model is modest (ROC-AUC 0.687): most returns are still missed, and
  most flags are wrong. Its value is ranking the riskiest few percent.

## How to run

```bash
python -m venv .venv
.venv/bin/pip install -r requirements.txt   # Windows: .venv\Scripts\pip install -r requirements.txt
```

Download the data (Kaggle, no login needed for the API endpoint used):
```bash
curl -L -o data/raw/shopin.zip "https://www.kaggle.com/api/v1/datasets/download/josephbenofficial/shopin"
# unzip into data/raw/ — you should get the 7 CSVs listed above
```

Run the notebook (163 cells, Sections 1–7) top to bottom in VS Code, then the app:
```bash
streamlit run app/streamlit_app.py
```

## Files

| Path | What it is |
|---|---|
| `order-return-risk-predictor.ipynb` | The whole project — 163 cells, Sections 1–7 |
| `app/streamlit_app.py` | Risk-score demo (pick a test order / build a profile) + Ops KPIs tab (Section 7) |
| `data/raw/` | The 7 ShopIN CSVs (download, not committed) |
| `data/processed/modelling_table.csv` | 14,121 delivered orders, leakage-safe features + target + split |
| `data/processed/test_predictions.csv` | Test orders with predicted probabilities |
| `data/processed/demand_forecast.csv` | Monthly orders + Oct–Dec 2024 forecast vs actual (Section 7.1) |
| `data/processed/ops_kpi_by_city.csv` | DS-1 Delhi / DS-2 Mumbai proxy KPIs (Section 7.4) |
| `models/lgbm_model.pkl` | Tuned LightGBM (final model) |
| `models/logreg_model.pkl`, `models/logreg_scaler.pkl` | Logistic baseline + scaler |
| `models/feature_columns.json` | 51 model input columns, in order |
| `reports/figures/` | 24 charts from the notebook (19 from Sections 1–6, 5 from Section 7) |
| `reports/business_summary.md` | One-page non-technical summary for Noon |
| `requirements.txt` | Pinned versions actually tested with |

## Next steps with real Noon data

1. A/B test the prompt on flagged orders — measure real prevention and
   abandonment instead of assuming them.
2. Add address quality and seller features — failed-delivery history,
   seller return rate and rating, noon Express vs standard delivery.
3. Add size and fit data — size charts, "true to size" votes, past size
   exchanges — the direct fix for the top return reason.
4. Re-train on Noon categories and White Friday, and re-check the
   threshold every quarter.
5. Calibrate the score so it can be read as a probability by operations.
6. For the dark-store role: replace the city proxy with a real
   dispatch-store ID, add stock levels for safety-stock work, packaging
   consumption for wastage work, and staffing / picking rates for
   productivity work — then re-run Section 7 on that data.
