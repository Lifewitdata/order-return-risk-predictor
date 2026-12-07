# Order Return and Refusal Risk Predictor

**Stop paying for returns after they have already happened.**

Most marketplaces find out an order was a bad one when the courier is already on the way back. This project flips that round: score every order for return risk *before* it ships, act only on the riskiest few percent, and prove the action makes money — not just that the model is clever.

**Author:** Isfaque Ansari — Data Analyst with 2 years of experience

> Note: no company data is used here. Statements about a marketplace are hypotheses based on its business model, and all figures from the public dataset are real measurements from that dataset. Hypothetical scale examples are labelled illustrative.

---

## 1. The business problem

A marketplace in the UAE, Saudi Arabia and Egypt, with many sellers on one platform, first-time buyers next to frequent shoppers, and card plus cash on delivery (COD) side by side.

In that business, every order that is returned or refused at the door is a cost with little to show for it. And it is usually handled reactively — after the money is already spent.

The business needs a way to identify which orders are likely to come back *before* they ship, and a way to act on that without harming genuine sales.

## 2. Why one bad order costs so much

A bad order does not cost "one return". It costs several things at once:

- Outbound shipping — already spent, not recoverable
- Reverse logistics — a second trip to collect or bring it back
- Handling and inspection — staff time to check, repackage and restock
- Write-off or markdown — fashion, beauty and electronics often cannot be resold at full price
- Payment costs — refund processing and gateway fees
- Capacity waste — a courier and warehouse slot used on an order that earned nothing
- Customer impact — a poor experience can cost the next purchase
- Seller friction — disputes over who bears the cost

Illustrative example, hypothetical numbers only: 1,000,000 orders a month at a 12% return or refusal rate is 120,000 orders going wrong. At AED 25 fully loaded per bad order, that is about AED 3.0 million a month. Even a small improvement is valuable at that scale.

## 3. Root causes — different causes, different fixes

The problem is not one thing. A single model that treats them as one thing gives weak results, so the analysis separates them wherever the data allows.

| Cause | Fix it points to |
|---|---|
| Size or fit uncertainty — fashion, footwear | Better size guidance and fit reviews |
| Product not as described — electronics, home | Seller quality action and listing audits |
| Bracketing — ordering several sizes / colours to keep one | Return policy design and risk scoring |
| COD refusal and impulse orders | Order confirmation and prepayment incentives |
| Wrong or unclear address | Address verification at checkout |
| Delivery delay leading to cancellation | Fix the ETA problem first |
| Abuse or fraud — a small group of customers | Account-level controls |

## 4. Who cares

- **Operations and logistics** — fewer wasted trips, lower reverse-logistics cost
- **Finance** — margin, write-offs and refund cost
- **Seller management** — seller quality and dispute rates
- **Category managers** — return rate by category
- **Growth and marketing** — conversion, since interventions must not suppress good orders
- **Customer experience** — satisfaction and repeat purchase

## 5. The questions this project answers

1. How large is the problem, and where is it concentrated — category, price band, customer type, region, seller?
2. Which returns are predictable at order time, and which are not?
3. Can the riskiest orders be flagged early enough to act?
4. What action should follow a high-risk flag, and is it worth its cost?
5. How can returns be reduced without losing more in sales than is saved?

## 6. The central trade-off

Acting too aggressively — blocking COD, adding friction, hiding free returns — drives genuine customers away, and lost sales can exceed the savings. Acting too gently leaves returns high.

The goal is therefore not to minimise returns, but to maximise net profit:

**Net value = (returns prevented × cost per return) − (genuine sales lost × margin) − (intervention cost)**

The model, the threshold and the intervention are all tuned against this equation.

## 7. Decision framework

- **Low risk — most orders:** no change, protect the smooth experience.
- **Medium risk:** a soft nudge — size guidance, an order-confirmation message, a better product-information prompt.
- **High risk — a small group:** a stronger action — a prepayment incentive for COD, a confirmation call, or review before dispatch.

Each action is tested with an A/B experiment before rollout and judged on net profit, not just return rate.

## 8. What was actually built

One notebook, 163 cells, Sections 1–7, plus a Streamlit app. No separate `src/` folder — everything the model needs lives in the notebook, in small steps.

1. **Load and check** 7 linked tables — shapes, missing values, duplicates, join integrity.
2. **EDA** on where returns concentrate: category, price band, month, payment method, basket size, customer history.
3. **Leakage-safe features.** The target is an *approved* return. Customer, category and seller history use only orders placed *before* the current one. Actual delivery information is never used — it happens after the order, and the return happens after delivery.
4. **Time-based split, not random.** Train on orders before 1 Oct 2024 (10,653 orders), test on Oct–Dec 2024 (3,468 orders, the sale quarter).
5. **Logistic Regression baseline, then LightGBM** (default, then tuned).
6. **SHAP** explanations for the model and for three individual orders.
7. **Cost model** that prices two interventions, instead of assuming the model saves money.
8. **Section 7 — operations angle:** demand forecast, delivery time, cost per order, and an ops KPI dashboard with the top two cities as store proxies.

## 9. Data — a public stand-in, labelled as such

**Source:** ShopIN — Synthetic Indian E-Commerce Dataset, Kaggle `josephbenofficial/shopin`, https://www.kaggle.com/datasets/josephbenofficial/shopin
Licence: CC0 (public domain). Fully synthetic.

Verified row counts, downloaded and counted 7 Dec 2026:

| File | Rows |
|---|---|
| customers.csv | 6,000 |
| sellers.csv | 900 |
| products.csv | 1,500 |
| orders.csv | 16,091 |
| order_items.csv | 24,986 |
| payments.csv | 16,091 |
| returns.csv | 1,891 |

Date range: 1 Jan 2023 – 31 Dec 2024. Delivered: 14,121 orders. Payments: UPI 6,994, COD 2,722, EMI 1,734, Credit Card 1,607, Debit Card 1,265, NetBanking 1,067, Wallet 702.

**This is not company data.** No marketplace publishes order-level data, and scraped listing data is product prices only, with no orders or returns. ShopIN is used here as a stand-in to demonstrate the method, and it is labelled that way in the notebook, here, and in the business summary. The mapping is honest: a multi-seller marketplace, COD common (16.9% of orders), an Oct–Nov sale spike (the analogue of a peak-season sale), and the same broad categories. **Currency is INR exactly as in the source — it is not converted.**

How ShopIN maps to the problem:
- Return history: `returns.csv` gives approved returns, linked to the original order.
- Customer behaviour: customer ID and purchase history are available.
- Category and price: product, category and price are available.
- COD risk: payment method is available, including COD.
- Missing: no size or fit data, no address quality, no seller rating history, and no discount column — payment equals order value + freight on every order, so discount is zero everywhere. Price band is used instead.

## 10. Key findings

- **Overall approved return rate 9.6%** of all orders, **10.9% of delivered orders** (1,539 of 14,121).
- **Category is the biggest split.** Item return rate: fashion women 24.5%, fashion men 23.2%, footwear 20.2%, electronics 8.5%, grocery 0.8%, books 1.4%.
- **Size issue is the top reason:** 530 of 1,599 approved returns (33.1%), then defective 422, wrong item 233, changed mind 212.
- **Returns take time:** median 9.1 days from delivery to return request, median 5.0 days from request to resolution. No return was requested before delivery.
- **The sale spike does not spike returns.** Oct–Nov hold 38.8% of all orders (about 3x a normal month) but return at 9.7% vs 9.5% in other months.
- **COD is not the problem.** COD returns at 9.1%, below the overall rate; EMI is highest at 11.1%.
- **Price does not drive returns.** Delivered return rate by price band: cheapest 20% 6.9%, 2nd 10.9%, 3rd 12.9%, 4th 12.4%, most expensive 20% 11.5%.
- **Bigger baskets return more:** 1 item 6.5% vs 3 items 17.5%.

## 11. Model results

Test period Oct–Dec 2024 (3,468 orders, 387 approved returns, base rate 11.2%), threshold 0.5:

| Model | ROC-AUC | PR-AUC | Precision | Recall | F1 |
|---|---|---|---|---|---|
| Logistic Regression (baseline) | 0.684 | 0.212 | 0.196 | 0.600 | 0.295 |
| LightGBM (default) | 0.633 | 0.168 | 0.181 | 0.243 | 0.207 |
| **LightGBM (tuned, final)** | **0.687** | **0.213** | **0.192** | **0.615** | **0.292** |

The default LightGBM is *worse* than the logistic baseline — with only 1,153 positive examples in training, deep trees memorise noise. The tuned model (200 trees, 7 leaves, min 200 orders per leaf, L2 = 10) is the final model.

Top SHAP drivers: number of distinct products, category past return rate, average item price, freight value, order value.

Accuracy is a poor metric here. Most orders are not returned, so a model that always predicts "no return" can look highly accurate and still be useless. Precision, recall and PR-AUC are reported instead.

## 12. Business impact — does it pay?

Cost assumptions are stated, not measured (the data has no cost table): one approved return costs its freight + INR 250 handling (about INR 589 on average in the test period); 40% of truly-returning flagged orders are prevented; lost margin is 20% of order value on flagged good orders that abandon.

- **Phone verification call (INR 40 per flag, 5% abandon): loses money at every threshold** (e.g. −INR 128,972 at threshold 0.6). Do not roll it out.
- **Cheap in-app size-guide / confirmation prompt (INR 2 per flag, 1% abandon): pays.** Best at threshold 0.60: 822 orders flagged, 170 of them actually returned, **net saving INR 11,421 in the 3-month test period** (about INR 45,684 annualised, rough — the test quarter includes the sale spike).

Acting on the **riskiest 10%** of test orders captures **23.5% of all returns** (91 of 387) at 26.3% precision — 2.36x the base rate. At the riskiest 2%, precision is 33.3%.

Sensitivity: the prompt pays at 40% prevention (INR 11,421) and at 60% (INR 31,598), but it loses money if prevention falls to 25% (−INR 3,712) — break-even is around 29%. It also turns negative fast if the prompt annoys people: 2% abandonment already loses INR 15,868. So the prompt must stay low-friction, and both rates need measuring in a real A/B test. Full sensitivity tables are in the notebook, Section 6.

## 13. Operations angle — Section 7

Added for a data scientist working with store operations. All numbers below are recomputed from the same ShopIN data.

- **Demand forecast:** seasonal naive forecasts Oct–Dec 2024 at **MAPE 4.6%, WAPE 3.7%** (1,485 / 1,601 / 717 against actual 1,530 / 1,630 / 789). A 3-month moving average fails badly (MAPE 56.1%) because it smooths away the sale spike. Forward forecast Jan–Mar 2025: 390 / 380 / 425 orders (1,195 total).
- **Delivery:** delivered orders take **7.45 days on average, 7.41 median**, and **53.9% arrive after the estimated date**. Delivery does not drive returns: returned orders took 7.48 days vs 7.45 for non-returned, and late orders return at 10.8% vs 11.0% on time. Only 85 approved returns (5.3%) even state late delivery as the reason.
- **Cost per order:** fulfilment costs **INR 383 per delivered order on average** (freight INR 283 measured + INR 40 packaging + INR 60 labour, both assumed). Laptops INR 767, jewellery INR 656 and mobiles INR 665 are dearest; grocery INR 284 and stationery INR 283 cheapest. One item INR 284, two INR 463, three INR 648. If the assumed INR 100 is halved the mean is INR 333; if it is 1.5x, INR 433 — the ranking does not change.
- **Stores (city proxies, not real stores):** the top two cities, Delhi and Mumbai (1,474 orders each), are almost identical — return rate 11.62% vs 11.43%, mean lag 7.56 vs 7.59 days, fulfilment cost INR 388 vs INR 380. City is not the lever; category is.

## 14. Scope, assumptions and risks

**In scope:** predicting return or refusal risk at order time, a cost-benefit threshold analysis, explaining the drivers, and recommending interventions.

**Out of scope:** fraud investigation workflows, changing return policy, seller contract changes, and building a production system. These are listed as next steps.

- Label definition: "return" means an approved return in `returns.csv`. 266 orders had only rejected / pending returns and count as not returned.
- Leakage risk: features use only information available at order time — checked in code.
- Fairness: risk scores must not unfairly penalise customers by area or by a demographic proxy, and this should be checked before rollout.
- Feedback effect: blocking risky orders stops us observing their outcomes, which biases future training data.
- Cost assumptions: cost per return is estimated, so results are shown across a range of values.
- Test window is the sale quarter (Oct–Dec 2024), the hardest quarter.
- The model is modest (ROC-AUC 0.687): most returns are still missed, and most flags are wrong. Its value is ranking the riskiest few percent.

Still not built, because ShopIN has no data for them: safety stock, packaging wastage, warehouse inwarding, and worker productivity would require invented data.

## 15. How to run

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

## 16. Files

| Path | What it is |
|---|---|
| `order-return-risk-predictor.ipynb` | The whole project — 163 cells, Sections 1–7 |
| `app/streamlit_app.py` | Risk-score demo + Ops KPIs tab (Section 7) |
| `data/raw/` | The 7 ShopIN CSVs (download, not committed) |
| `data/processed/modelling_table.csv` | 14,121 delivered orders, leakage-safe features + target + split |
| `data/processed/test_predictions.csv` | Test orders with predicted probabilities |
| `data/processed/demand_forecast.csv` | Monthly orders + Oct–Dec 2024 forecast vs actual |
| `data/processed/ops_kpi_by_city.csv` | City-proxy store KPIs |
| `models/lgbm_model.pkl` | Tuned LightGBM (final model) |
| `models/logreg_model.pkl`, `models/logreg_scaler.pkl` | Logistic baseline + scaler |
| `models/feature_columns.json` | 51 model input columns, in order |
| `reports/figures/` | 24 charts from the notebook |
| `reports/business_summary.md` | One-page non-technical summary |
| `requirements.txt` | Pinned versions actually tested with |

## 17. Next steps

1. A/B test the prompt on flagged orders — measure real prevention and abandonment instead of assuming them.
2. Add address quality and seller features — failed-delivery history, seller return rate and rating, express vs standard delivery.
3. Add size and fit data — size charts, "true to size" votes, past size exchanges — the direct fix for the top return reason.
4. Re-train on peak-season categories and re-check the threshold every quarter.
5. Calibrate the score so it can be read as a probability by operations.
6. For a store-operations role: replace the city proxy with a real dispatch-store ID, add stock levels for safety-stock work, packaging consumption for wastage work, and staffing / picking rates for productivity work — then re-run Section 7 on that data.
