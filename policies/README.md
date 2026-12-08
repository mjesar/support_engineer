# Policies

The store's rules, written for customers. `search_policies` (lesson 6) searches the `*_policy.md` files; this
README is not indexed.

The store and its rules are fictional, written to test retrieval. They are not legal advice and do not follow
Brazilian consumer law, which gives online buyers rights that these rules leave out.

Each `##` section covers one topic. Some rules have exceptions in another section or file on purpose,
because that is where weak retrieval fails.

## Planted orders and the rule that decides them

| Order | Scenario | Section | Answer |
| --- | --- | --- | --- |
| 1 | In transit, past its estimate, last scan 11 days ago | Shipping: Late deliveries | Wait, no replacement yet |
| 2 | Carrier exception, past its estimate | Shipping: Lost packages | Replacement, with approval |
| 3 | Delivered 40 days ago, no membership on record | Returns: Return window | Refuse the return |
| 4 | Final sale item, not damaged | Returns: Final sale items | Refuse the return |
| 5 | Two identical payments | Refunds: Duplicate charges | Refund the extra payment, with approval |

Days count from the last `bin/rails data:plant_scenarios` run, so rerun it before demos and evals.

## Questions that need an exception

| Question | Easy wrong answer | Right answer |
| --- | --- | --- |
| My final sale lamp arrived broken. Can I return it? | No, it is final sale | Yes, if reported within 7 days of delivery |
| I bought this at 50% off. Can I return it? | No, it is final sale | Yes, if it is inside the window and not marked final sale |
| I'm a member. Can I return a sofa after 30 days? | Yes, members have 45 days | No, furniture has 14 days |
| My order is R$ 500 of furniture. Is shipping free? | Yes, it is over R$ 200 | No, furniture never ships free |
| Do you price match other stores? | Any invented rule | The policies do not say |
