# Order Return Risk — one-page summary for Noon, Dubai

## The problem in one line

About 1 in 9 delivered orders comes back. Each return costs Noon return
shipping plus handling — and a bad return experience is often the last
thing a customer remembers.

## What we found

- **Fashion is where returns live.** Women's fashion returns at 24.5% and
  men's fashion at 23.2% of items; grocery returns at 0.8%. Electronics
  sits at 8.5%.
- **Size is the top reason.** A third of all approved returns (33.1%) are
  size issues — concentrated in fashion and footwear.
- **The sale does not cause returns.** October–November brings about 3x
  the orders (the White Friday pattern), but the return rate stays flat.
- **Cash on Delivery is not the problem.** COD orders return less often
  than average (9.1%). The highest-return payment is EMI (11.1%).
- **Bigger baskets return more.** Orders with 3 items return at 17.5%,
  vs 6.5% for single-item orders.

## What the model does

It scores every order at checkout on things known at that moment — the
category, the basket, the payment method, and the customer's past return
history (only earlier orders count). It was trained on 2023 and early 2024
and tested on the Oct–Dec 2024 sale quarter.

Acting on the **riskiest 10% of orders catches 23.5% of all returns** —
more than double the rate you would get by picking orders at random.

## What to do with it — and what not to do

**Do this:** show the riskiest orders a size guide and a quick
delivery/COD confirmation inside the app before dispatch. It is cheap
(INR 2 per flagged order in our costing) and low-friction. At the best
threshold it saves a net **INR 11,421 in the 3-month test period**
(about INR 45,684 annualised, rough).

**Do not do this:** phone every flagged order to verify it. A manual
call costs far more than it saves and puts good customers off — it loses
money at every threshold we tested.

## What to be careful about

- This is a demonstration on public synthetic data standing in for Noon,
  not real Noon orders. The pattern is realistic; the rupee amounts are
  not Noon money, and the currency is INR, not AED.
- The savings assume 40% of flagged returning orders are prevented by the
  prompt, and that only 1% of good flagged orders abandon the purchase.
  Both numbers need a real A/B test before anyone budgets against them.
- The model is modest — it ranks the riskiest orders well, but it cannot
  predict most returns. Defective and wrong-item returns, for example,
  have almost nothing to do with the order itself.

## The operations angle (new, Section 7)

For a dark-store team, three more numbers from the same data. Demand is
highly seasonal: a simple same-month-last-year forecast predicted
Oct–Dec 2024 within 4.6% on average, while a moving average missed the
sale spike completely — plan stock around the sale calendar, not around
recent averages. Delivery takes 7.45 days on average and more than half
of orders (53.9%) arrive after the estimated date, but slow delivery
does not drive returns, so fixing the estimate matters more than
speeding up delivery for returns. Fulfilment costs about INR 383 per
delivered order (freight INR 283 plus INR 40 packaging and INR 60
labour, both stated assumptions). The two biggest cities, used as
stand-in stores, barely differ — returns 11.6% vs 11.4%, delivery
7.56 vs 7.59 days — so the lever is category, not city. These two
cities are proxies only: there is no real dark-store, stock, packaging
or staffing data in this dataset.

## Next step

Run a small A/B test: prompt vs no prompt on the riskiest orders, and
measure the real prevention and abandonment rates. If the prompt holds
up, extend it to size and fit data — that is where a third of returns
come from.
