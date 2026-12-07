# ShopIN data — order return risk predictor
#
# Source: ShopIN — Synthetic Indian E-Commerce Dataset
# Kaggle: josephbenofficial/shopin
# https://www.kaggle.com/datasets/josephbenofficial/shopin
# Licence: CC0 (public domain). Fully synthetic.
#
# Download (no Kaggle login needed for this endpoint):
#   curl -L -o shopin.zip "https://www.kaggle.com/api/v1/datasets/download/josephbenofficial/shopin"
#   unzip shopin.zip into this folder (data/raw/)
#
# Verified row counts, downloaded 7 Dec 2026:
#   customers.csv    6,000
#   sellers.csv        900
#   products.csv     1,500
#   orders.csv      16,091   (1 Jan 2023 – 31 Dec 2024)
#   order_items.csv 24,986
#   payments.csv    16,091
#   returns.csv      1,891
#
# This data stands in for Noon (Dubai) order data, which does not exist in
# public. It is NOT real Noon data. Currency is INR as in the source — it
# is not converted to AED. See README.md for the mapping and the limits.
