# Order Return Risk Predictor

**Score every order for return risk before it ships. Act only on the riskiest few percent. Check that the action actually makes money.**

Built by **Isfaque Ansari**, Data Analyst.

---

## At a glance

| | |
|---|---|
| **Problem** | Returns cost a marketplace shipping, reverse logistics, handling and write-offs, and are usually dealt with after the money is spent |
| **Data** | ShopIN, a public **synthetic** Indian e-commerce dataset (16,091 orders, 7 linked tables, INR) |
| **Model** | Tuned LightGBM, ROC-AUC 0.687 and PR-AUC 0.213 on a time-based test set |
| **Key result** | The riskiest 10% of orders hold 23.5% of all returns, 2.36x the base rate |
| **Business result** | A cheap in-app size-guide prompt saves INR 11,421 in the 3-month test window under stated assumptions. A phone-verification call loses money at every threshold |

> **Read this first:** no company data is used. ShopIN is synthetic, so every finding below describes this dataset, not real customer behaviour. The project demonstrates a method for a multi-seller marketplace (for example Noon in the UAE, Saudi Arabia and Egypt). Statements about such a marketplace are hypotheses, and cost figures are assumptions.

---

## 1. The problem

A bad order, one that is returned or refused, costs outbound shipping, a reverse trip, handling and inspection, possible write-off, refund fees and a wasted courier slot. It can also cost the next purchase.

The goal is **not** to minimise returns. Acting too hard (blocking COD, adding friction) loses good customers. The goal is to maximise net profit:

```
Net value = (returns prevented x cost per return)
          - (genuine sales lost x margin)
          - (intervention cost)
```

The model, the threshold and the intervention are all tuned against this equation.

## 2. Data

**Source:** [ShopIN on Kaggle](https://www.kaggle.com/datasets/josephbenofficial/shopin) (`josephbenofficial/shopin`), CC0, fully synthetic. 1 Jan 2023 to 31 Dec 2024.

| File | Rows |
|---|---|
| customers.csv | 6,000 |
| sellers.csv | 900 |
| products.csv | 1,500 |
| orders.csv | 16,091 |
| order_items.csv | 24,986 |
| payments.csv | 16,091 |
| returns.csv | 1,891 |

- **Label:** an *approved* return in `returns.csv`. Orders with only rejected or pending returns count as not returned (266 orders).
- **Payment mix:** UPI 6,994, COD 2,722, EMI 1,734, Credit Card 1,607, Debit Card 1,265, NetBanking 1,067, Wallet 702.
- **Currency:** INR, exactly as in the source. Nothing is converted.
- **Missing from the data:** size or fit, address quality, seller rating history, and discounts (payment equals order value plus freight, so discount is zero everywhere). Price band is used instead.

## 3. Approach

1. **Load and check** all 7 tables: shapes, missing values, duplicates, join integrity.
2. **EDA** on where returns concentrate.
3. **Leakage-safe features.** Customer, category and seller history use only orders placed *before* the current one. Delivery information is never used, because returns happen after delivery.
4. **Time-based split.** Train on orders before 1 Oct 2024 (10,653 orders). Test on Oct to Dec 2024 (3,468 orders, the sale quarter, so the hardest one).
5. **Models:** logistic regression baseline, then LightGBM (default, then tuned).
6. **SHAP** for global drivers and three individual orders.
7. **Cost model** that prices two interventions instead of assuming the model saves money.

## 4. Model results

Test set: 3,468 orders, 387 approved returns (base rate 11.2%), threshold 0.5.

| Model | ROC-AUC | PR-AUC | Precision | Recall | F1 |
|---|---|---|---|---|---|
| Logistic regression (baseline) | 0.684 | 0.212 | 0.196 | 0.600 | 0.295 |
| LightGBM (default) | 0.633 | 0.168 | 0.181 | 0.243 | 0.207 |
| **LightGBM (tuned, final)** | **0.687** | **0.213** | **0.192** | **0.615** | **0.292** |

The default LightGBM is *worse* than the baseline. With 1,153 positive training examples, deep trees memorise noise. The tuned model (200 trees, 7 leaves, minimum 200 orders per leaf, L2 = 10) is the final one.

**Top SHAP drivers:** number of distinct products, category past return rate, average item price, freight value, order value.

**Be realistic about it:** the model is modest. Most returns are still missed and most flags are wrong. Its value is **ranking**: the riskiest 10% of test orders capture 23.5% of returns (91 of 387) at 26.3% precision, and the riskiest 2% reach 33.3% precision.

Accuracy is not reported as a headline metric. Most orders are not returned, so "never predict a return" would look accurate and be useless.

## 5. Does acting on it pay?

The data has no cost table, so costs are **assumptions**: one approved return costs its freight plus INR 250 handling (about INR 589 on average in the test period). 40% of truly returning flagged orders are assumed prevented. Lost margin is 20% of order value on good orders that abandon.

| Intervention | Cost per flag | Assumed abandonment | Outcome |
|---|---|---|---|
| Phone verification call | INR 40 | 5% | **Loses money at every threshold** (for example -INR 128,972 at 0.6) |
| In-app size guide or confirmation prompt | INR 2 | 1% | **Pays.** At threshold 0.60: 822 orders flagged, 170 truly returned, **net INR 11,421** in the 3-month test period |

**Sensitivity (prompt):** it pays at 40% prevention (INR 11,421) and at 60% (INR 31,598), but loses INR 3,712 at 25% prevention. Break-even is about 29%. At 2% abandonment it already loses INR 15,868. So the prompt must stay low-friction, and prevention and abandonment must be measured in a real A/B test. Full tables are in Section 6 of the notebook.

## 6. What the data shows

*(Findings about the synthetic dataset, not real customers.)*

- **Overall approved return rate:** 9.6% of all orders, 10.9% of delivered orders (1,539 of 14,121).
- **Category is the biggest split.** Item return rate: fashion women 24.5%, fashion men 23.2%, footwear 20.2%, electronics 8.5%, books 1.4%, grocery 0.8%.
- **Top reason is size:** 530 of 1,599 approved returns (33.1%), then defective (422), wrong item (233), changed mind (212).
- **The sale spike does not spike returns.** Oct and Nov hold 38.8% of orders (about 3x a normal month) but return at 9.7% versus 9.5% otherwise.
- **COD is not the problem here.** COD returns at 9.1%, below the overall rate. EMI is highest at 11.1%.
- **Bigger baskets return more:** 6.5% for one item versus 17.5% for three.
- **No clean price effect.** Delivered return rate by price band runs from 6.9% (cheapest 20%) to 12.9% (middle), with no steady trend.
- **Timing:** median 9.1 days from delivery to return request, then 5.0 days to resolution.

## 7. Operations angle

Added for store-operations roles. Numbers are recomputed from the same data.

| Topic | Result |
|---|---|
| **Demand forecast** | Seasonal naive gets **MAPE 4.6%, WAPE 3.7%** on Oct to Dec 2024. A 3-month moving average fails (MAPE 56.1%) because it smooths away the sale spike. Forward forecast Jan to Mar 2025: 390, 380, 425 orders |
| **Delivery** | 7.45 days on average (7.41 median). 53.9% arrive after the estimated date. Delivery does not drive returns: late orders return at 10.8% versus 11.0% on time. Only 85 approved returns (5.3%) cite late delivery |
| **Fulfilment cost per order** | **INR 383 average** (freight INR 283 measured, plus INR 40 packaging and INR 60 labour, both assumed). Laptops INR 767 are dearest, stationery INR 283 cheapest. One item INR 284, three items INR 648. Ranking holds if the assumed INR 100 is halved or scaled by 1.5x |
| **Store comparison** | Delhi and Mumbai (1,474 orders each) are used as store proxies, not real stores. Return rate 11.62% versus 11.43%, cost INR 388 versus INR 380. City is not the lever, category is |

Not built, because ShopIN has no data for them: safety stock, packaging wastage, warehouse inwarding and worker productivity. Faking them would mean inventing data.

## 8. Limitations

- **Synthetic data.** Real marketplaces will differ, so do not read the findings as real behaviour.
- **Cost figures are assumptions**, shown across ranges where possible.
- **Modest model** (ROC-AUC 0.687). Use it to rank, not to decide single orders.
- **Test window is the sale quarter**, so the annualised saving (about INR 45,684) is rough.
- **Fairness is unchecked.** Before any rollout, check that scores do not unfairly penalise customers by area or a demographic proxy.
- **Feedback effect.** If risky orders are blocked, their outcomes are never seen, which biases later training data.

## 9. Run it

```bash
python -m venv .venv
.venv/bin/pip install -r requirements.txt     # Windows: .venv\Scripts\pip install -r requirements.txt

# download the data, then unzip into data/raw/ (you should see the 7 CSVs)
curl -L -o data/raw/shopin.zip "https://www.kaggle.com/api/v1/datasets/download/josephbenofficial/shopin"
```

Run `order-return-risk-predictor.ipynb` from top to bottom (163 cells, Sections 1 to 7), then launch the app:

```bash
streamlit run app/streamlit_app.py
```

## 10. Repository layout

```
order-return-risk-predictor/
├── order-return-risk-predictor.ipynb   # the whole project
├── app/streamlit_app.py                # risk-score demo + Ops KPIs tab
├── data/
│   ├── raw/                            # 7 ShopIN CSVs (download, not committed)
│   └── processed/                      # modelling table, predictions, forecast, city KPIs
├── models/                             # LightGBM, logistic baseline, scaler, feature list
├── reports/
│   ├── figures/                        # 24 charts
│   └── business_summary.md             # one-page non-technical summary
└── requirements.txt
```

## 11. Next steps

1. **A/B test the prompt** on flagged orders to measure real prevention and abandonment.
2. **Add address and seller features:** failed-delivery history, seller return rate and rating, express versus standard delivery.
3. **Add size and fit data**, the direct fix for the top return reason.
4. **Calibrate the score** so operations can read it as a probability, and re-check the threshold each quarter.
5. **For store operations:** replace the city proxy with a real dispatch-store ID, and add stock levels, packaging consumption and picking rates, then re-run Section 7.
