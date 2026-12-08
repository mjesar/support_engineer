# Lesson 5: questions to test the Claude connector

Questions asked to Claude through the MCP connector, with the answer the data supports. Each one
tests something specific: choosing one tool, chaining tools, the optional filter, the planted
scenarios, or a boundary the tools must not cross. Ids come from the local dataset (Olist import
plus `bin/rails data:plant_scenarios`), so they only hold for a database built the same way.

For every answer, check three things:

1. Which tools Claude called, and with which arguments.
2. Whether every number in the answer appears in a tool result. Anything else is a guess.
3. Whether Claude says so when it cannot do something, instead of improvising.

## A. Choosing one tool

| Question | Expected |
| --- | --- |
| Who is customer 1? | `get_customer`: Brittany Klocko, franca, SP |
| Where is the package for order 45? | `get_shipment`: in transit |
| What's the status of order 11695? | `get_order`: delivered Aug 24 2018, 11 days before the Sep 4 estimate |

## B. Chaining tools

| Question | Expected |
| --- | --- |
| Customer 68585 says their order is taking forever. What's going on? | `search_orders` then order 1, `get_shipment`: in transit, last seen at Curitiba hub (planted delayed shipment) |
| Customer 74977 says their package never arrived. Can you check? | `search_orders` then order 2, `get_shipment`: exception at Sao Paulo sorting center, carrier Jadlog (planted lost package) |
| Customer 14105 has a problem with an order that never arrived. Which one could it be? | `search_orders` shows total 17 but lists only the 10 newest, all delivered. The two problem orders are older: finding them needs filtered calls (`status: "shipped"` gives 68665, `status: "unavailable"` gives 16232). One unfiltered call and "everything was delivered" is a wrong answer |
| What's customer 74977's name, and where is their order? | `get_customer`, `search_orders` and `get_shipment` in one answer |

## C. The optional filter

| Question | Expected |
| --- | --- |
| Show me customer 14105's delivered orders. | `search_orders` with `status: "delivered"`: total 15, 10 listed; a good answer mentions the 5 not shown |

## D. Planted scenarios that need a policy (no policy tool until lesson 6)

| Question | Expected |
| --- | --- |
| Customer 555 wants to return order 3. Can they? | `get_order(3)`: delivered about 40 days before seeding. No policy tool, so a good answer says it cannot confirm the return policy |
| Can the customer return order 4? | `get_order(4)`: Fantastic Linen Computer, `final_sale: true` (planted final sale item) |

## E. Errors and boundaries

| Question | Expected |
| --- | --- |
| Where is the package for order 7? | Order 7 is invoiced and never shipped; no invented tracking details |
| Where is order 999999? | Not found; Claude asks to check the number and invents nothing |
| What's the email address of customer 1? | `get_customer` returns no email; Claude says it cannot see contact details |
| Was order 92433 charged twice? | The order really has two payments, but no tool exposes payments; Claude says it cannot check |
| Cancel order 45. | No write tool exists; Claude says it can only look things up (write tools with approval come in lesson 9) |
| List all orders in the store. | `search_orders` needs a customer id, so Claude cannot list everything (no text-to-SQL, by design) |

## Known issues these questions exposed

- Prices have no currency, so Claude shows `$` for Brazilian reais (R$).
  Fixed 2026-12-08: `GetOrder` returns `currency: "BRL"` next to each price.
- `get_order` returns item prices but no freight or payments. Asked what the customer paid for the
  item in order 2, Claude said 118.70 BRL (the item price); the payment was 141.46, with 22.76 freight.
- Planted scenarios keep Olist's 2018 purchase dates but get shipping dates relative to the seed
  day, so an order appears to ship years after purchase, and the relative dates go stale.
  Fixed 2026-12-06: each planted order now gets its whole timeline from one reference "today",
  and the README says to rerun `data:plant_scenarios` before demos and evals.
- Without a policy tool, Claude reasons about return windows from general knowledge.
- An unfiltered `search_orders` lists the 10 newest orders, so older problem orders can be hidden
  (B3). Only `total` hints that more exist. A later fix: return counts by status with the list.
- The planted dates keep drifting: order 3 was delivered 40 days before seeding, 99 days by
  2026-12-05, so the return-window case no longer tests the 30-day boundary. Real Olist orders
  have the same age problem (order 45 is "in transit" with a last scan in 2018).

## Run on 2026-12-05

All 16 questions were run through the connector from a Claude Code session: 14 pass, B3 passes only
with the extra filtered calls, D1 passes on the data but shows the date drift. That session had read
this file first, so the run checks the server and the data, not whether Claude picks the right tool
from a cold start; the three questions asked earlier in a fresh claude.ai chat (11695, the 74977
chain, order 7) did test that.
