"""Order Return Risk Predictor — Streamlit demo app (Noon Dubai, ShopIN stand-in data).

Run from the project root:
    streamlit run app/streamlit_app.py

The app loads the tuned LightGBM model trained in the notebook
(models/lgbm_model.pkl) and nothing else. Two sections:
  Return risk — 1. Pick a real test order and see its risk score + why it was flagged.
  2. Build an order profile of your own and see how the score moves.
  Ops KPIs (Section 7) — demand forecast, delivery lag, cost per order,
  and the DS-1 / DS-2 city-proxy comparison.

Data note: this is synthetic ShopIN data standing in for Noon. Currency is
INR as in the source data. Nothing here is real Noon data.
"""

import json
from pathlib import Path

import joblib
import numpy as np
import pandas as pd
import streamlit as st

ROOT = Path(__file__).resolve().parent.parent
THRESHOLD = 0.60  # recommended threshold from the notebook, Section 6

st.set_page_config(page_title="Noon — Order Return Risk", layout="wide")
st.title("Order Return Risk Predictor — Noon, Dubai")
st.caption(
    "Demo on public synthetic data (ShopIN) standing in for Noon. "
    "Currency is INR as in the source data. Nothing here is real Noon data."
)


@st.cache_resource
def load_artifacts():
    model = joblib.load(ROOT / "models" / "lgbm_model.pkl")
    with open(ROOT / "models" / "feature_columns.json") as f:
        feature_columns = json.load(f)
    table = pd.read_csv(ROOT / "data" / "processed" / "modelling_table.csv")
    preds = pd.read_csv(ROOT / "data" / "processed" / "test_predictions.csv")
    return model, feature_columns, table, preds


model, FEATURE_COLUMNS, TABLE, PREDS = load_artifacts()
BASE_RATE = float(TABLE["is_returned"].mean())

@st.cache_data
def load_ops():
    """Section 7 data: forecast + DS-proxy KPIs (notebook outputs) and
    delivery / cost summaries recomputed from the raw CSVs."""
    fc = pd.read_csv(ROOT / "data" / "processed" / "demand_forecast.csv")
    kpi = pd.read_csv(ROOT / "data" / "processed" / "ops_kpi_by_city.csv")
    o = pd.read_csv(
        ROOT / "data" / "raw" / "orders.csv",
        parse_dates=["order_purchase_timestamp", "order_delivered_customer_date",
                     "order_estimated_delivery_date"],
    )
    d = o[o["order_status"] == "delivered"].copy()
    d["lag_days"] = (d["order_delivered_customer_date"] - d["order_purchase_timestamp"]).dt.total_seconds() / 86400
    d["late_days"] = (d["order_delivered_customer_date"] - d["order_estimated_delivery_date"]).dt.total_seconds() / 86400
    d["is_late"] = (d["late_days"] > 0).astype(int)
    ret = pd.read_csv(ROOT / "data" / "raw" / "returns.csv")
    approved = set(ret.loc[ret["return_status"] == "approved", "order_id"])
    d["is_returned"] = d["order_id"].isin(approved).astype(int)
    it = pd.read_csv(ROOT / "data" / "raw" / "order_items.csv")
    cost = it.groupby("order_id").agg(order_value=("price", "sum"), freight_value=("freight_value", "sum"))
    d = d.merge(cost, on="order_id", how="left")
    d["fulfil_cost"] = d["freight_value"] + 40.0 + 60.0  # INR 40 packaging + INR 60 labour, assumed (Section 7.3)
    return fc, kpi, d


def empty_row():
    """One all-zero model input row, indexed by the trained feature columns."""
    return pd.DataFrame(np.zeros((1, len(FEATURE_COLUMNS))), columns=FEATURE_COLUMNS)


def fill_numeric(row, values):
    for k, v in values.items():
        if k in row.columns:
            row.loc[0, k] = v
    return row


def fill_onehot(row, column, value):
    col = f"{column}_{value}"
    if col in row.columns:
        row.loc[0, col] = 1.0
    return row


def predict(row):
    return float(model.predict_proba(row)[0, 1])


def top_drivers(row, n=3):
    """Top SHAP drivers for one row, as (feature, shap_value) pairs."""
    try:
        import shap

        explainer = shap.TreeExplainer(model)
        sv = explainer.shap_values(row)
        if isinstance(sv, list):
            sv = sv[1]
        sv = np.asarray(sv).ravel()
        order = np.argsort(-np.abs(sv))[:n]
        return [(row.columns[i], float(sv[i])) for i in order]
    except Exception:
        imp = pd.Series(model.feature_importances_, index=FEATURE_COLUMNS)
        return [(f, float(imp[f])) for f in imp.sort_values(ascending=False).head(n).index]


def show_result(proba, actual=None):
    st.metric("Return risk score", f"{proba:.1%}")
    st.progress(min(max(proba, 0.0), 1.0))
    if proba >= THRESHOLD:
        st.error(
            f"FLAG — score is at or above the {THRESHOLD:.2f} action threshold. "
            "Show the size-guide / fit check and COD confirmation prompt."
        )
    else:
        st.success(
            f"No flag — score is below the {THRESHOLD:.2f} action threshold. "
            "Ship as normal."
        )
    st.caption(
        f"Base return rate in the data is {BASE_RATE:.1%}. "
        f"A score of {proba:.1%} is about {proba / BASE_RATE:.1f}x the base rate."
    )
    if actual is not None:
        st.info(f"What actually happened to this order: {'RETURNED' if actual == 1 else 'not returned'}.")


tab = st.radio("Section", ["Return risk", "Ops KPIs (Section 7)"], horizontal=True)
if tab == "Return risk":
    mode = st.radio(
        "Choose a mode",
        ["Pick a real test order", "Build an order profile"],
        horizontal=True,
    )

    if mode == "Pick a real test order":
        ranked = PREDS.sort_values("proba_tuned_lgbm", ascending=False).reset_index(drop=True)
        labels = [
            f"{r.order_id[:8]}… — {r.main_category} — INR {r.order_value:,.0f} — "
            f"risk {r.proba_tuned_lgbm:.0%} — {'returned' if r.is_returned == 1 else 'not returned'}"
            for r in ranked.itertuples()
        ]
        choice = st.selectbox("Test order (riskiest first)", labels)
        picked = ranked.iloc[labels.index(choice)]
        row = TABLE[TABLE["order_id"] == picked["order_id"]].iloc[[0]]

        col1, col2 = st.columns(2)
        with col1:
            st.subheader("Order")
            st.write(f"**Order:** {picked['order_id']}")
            st.write(f"**Category:** {picked['main_category']}")
            st.write(f"**Payment:** {picked['payment_method']}")
            st.write(f"**Order value:** INR {picked['order_value']:,.0f}")
            st.write(f"**Items:** {int(picked['n_items'])}")
            st.write(f"**Purchased:** {picked['order_purchase_timestamp']}")
        with col2:
            st.subheader("Risk")
            show_result(float(picked["proba_tuned_lgbm"]), actual=int(picked["is_returned"]))

        # Rebuild the model row from the modelling table for SHAP
        feat = empty_row()
        src = row.iloc[0]
        numeric = {k: src[k] for k in TABLE.columns if k in FEATURE_COLUMNS}
        feat = fill_numeric(feat, numeric)
        feat = fill_onehot(feat, "main_category", src["main_category"])
        feat = fill_onehot(feat, "payment_method", src["payment_method"])
        st.subheader("Why this score? Top drivers (SHAP)")
        for name, val in top_drivers(feat):
            direction = "pushes risk UP" if val > 0 else "pushes risk DOWN"
            st.write(f"- **{name}** ({val:+.3f}) — {direction}")

    else:
        st.subheader("Build an order profile")
        c1, c2, c3 = st.columns(3)
        with c1:
            category = st.selectbox("Main category", sorted(TABLE["main_category"].unique()))
            payment = st.selectbox("Payment method", sorted(TABLE["payment_method"].unique()))
            order_value = st.slider("Order value (INR)", 100, 200000, 7500, step=100)
            n_items = st.slider("Items in basket", 1, 3, 1)
        with c2:
            prior_orders = st.slider("Customer's earlier orders", 0, 12, 0)
            prior_ratio = st.slider("Customer's past return ratio", 0.0, 1.0, 0.0, step=0.05)
            days_since = st.slider("Days since last order (365 = first order)", 1, 365, 365)
            installments = st.slider("Payment installments", 1, 12, 1)
        with c3:
            cat_rate = st.slider("Category's past return rate", 0.0, 0.30, 0.11, step=0.01)
            month = st.selectbox("Purchase month", list(range(1, 13)), index=9)
            est_days = st.slider("Estimated delivery days", 1, 14, 7)
            freight = st.slider("Freight (INR)", 0, 1600, 200, step=10)

        if st.button("Score this order"):
            feat = empty_row()
            feat = fill_numeric(
                feat,
                {
                    "order_value": order_value,
                    "freight_value": freight,
                    "n_items": n_items,
                    "n_products": n_items,
                    "avg_item_price": order_value / n_items,
                    "max_item_price": order_value,
                    "max_same_cat": 1,
                    "n_cats": 1,
                    "payment_installments": installments,
                    "est_deliv_days": est_days,
                    "dow": 2,
                    "month": month,
                    "is_weekend": 0,
                    "is_sale_period": 1 if month in (10, 11) else 0,
                    "cust_prior_orders": prior_orders,
                    "cust_prior_spend": prior_orders * 20000,
                    "cust_prior_return_ratio": prior_ratio,
                    "days_since_last_order": days_since,
                    "cat_prior_return_rate": cat_rate,
                    "sell_prior_return_rate": BASE_RATE,
                    "price_band": int(np.searchsorted([2399, 5148, 11047, 33599], order_value)),
                },
            )
            feat = fill_onehot(feat, "main_category", category)
            feat = fill_onehot(feat, "payment_method", payment)
            proba = predict(feat)
            show_result(proba)
            st.subheader("Why this score? Top drivers (SHAP)")
            for name, val in top_drivers(feat):
                direction = "pushes risk UP" if val > 0 else "pushes risk DOWN"
                st.write(f"- **{name}** ({val:+.3f}) — {direction}")
            st.caption(
                "Defaults used for things the form does not ask: one distinct product per "
                "item, no bracketing, seller history = overall base rate, weekday order."
            )

else:
    st.subheader("Ops KPIs — Section 7 (dark-store angle)")
    st.caption(
        "DS-1 / DS-2 are customer-city proxies (Delhi / Mumbai), NOT real dark stores. "
        "Cost per order uses INR 40 packaging + INR 60 labour as stated assumptions. "
        "Currency is INR as in the source data."
    )
    fc, kpi, d = load_ops()
    c1, c2, c3, c4 = st.columns(4)
    c1.metric("Mean delivery lag", f"{d['lag_days'].mean():.2f} days")
    c2.metric("Late (after estimated date)", f"{d['is_late'].mean():.1%}")
    c3.metric("Mean fulfil cost / order", f"INR {d['fulfil_cost'].mean():,.0f}")
    c4.metric("Seasonal-naive forecast MAPE (Oct-Dec 2024)", "4.6%")
    st.subheader("Demand forecast vs actual (Oct-Dec 2024 holdout)")
    st.dataframe(fc.set_index("month"))
    st.write("Forward forecast, seasonal naive (Jan-Mar 2025): 390 / 380 / 425 orders — 1,195 in total. "
             "Moving averages miss the sale spike (MAPE 56% for 3-month MA).")
    st.subheader("Delivery lag")
    st.write(f"Delivered orders: {len(d):,}. Mean lag {d['lag_days'].mean():.2f} days, median "
             f"{d['lag_days'].median():.2f}, p90 {d['lag_days'].quantile(0.9):.2f}, max {d['lag_days'].max():.1f}. "
             f"Late share {d['is_late'].mean():.1%}. Delivery does not drive returns here: "
             f"returned orders averaged {d.loc[d['is_returned'] == 1, 'lag_days'].mean():.2f} days vs "
             f"{d.loc[d['is_returned'] == 0, 'lag_days'].mean():.2f} for non-returned.")
    st.subheader("DS-1 vs DS-2 (city proxies)")
    st.dataframe(kpi.set_index("store"))
    st.write("DS-1 Delhi vs DS-2 Mumbai: return rate 11.62% vs 11.43%, mean lag 7.56 vs 7.59 days, "
             "fulfilment cost INR 388 vs INR 380. No operational gap to chase — city is not the lever, category is.")

st.divider()
st.caption(
    "Model: tuned LightGBM (ROC-AUC 0.687, PR-AUC 0.213 on Oct–Dec 2024 test data). "
    "Action threshold 0.60 from the notebook's cost model. "
    "See README.md for limitations — especially that the data is synthetic, the "
    "cost assumptions are stated, not measured, and DS-1 / DS-2 are city proxies, not real dark stores."
)
