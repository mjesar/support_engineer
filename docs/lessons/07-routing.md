# Lesson 7: routing, so a needed step is never forgotten

The customer of order 2 writes: "My parcel never came. It is order 2. What can you do?" A good answer needs two
things: the facts of the order, and the store's rule for lost parcels. After lesson 6 the agent had a tool for
both, but it looked up the order, skipped the policy, and offered an investigation it had no way to start.

Having a tool does not mean the model will use it. This lesson adds a **router**: one small model call that
reads the message first and says what it needs. Plain Ruby then acts on that answer.

Last updated: 2026-12-15

## Status

- [x] `Route`: the router's answer, two yes/no fields and a summary. It replaces lesson 2's `Triage` and `NextStep`
- [x] `Router`: one model call with that schema and no tools
- [x] `AnswerCustomer`: fetches the policies in code when the router says they are needed
- [x] A prompt rule: never promise an action the agent cannot do
- [x] `get_order` returns `late` and `shipment_status`
- [x] Specs: 9 new examples
- [ ] The three older recorded replies recorded again with the new prompt and fields
- [ ] "Can I return order 2?" and "Where is order 2?" checked again with the final version
- [ ] Pull request merged and tag `lesson-07`

## How it works

Think of a clinic. The receptionist does not treat anyone: they tick boxes on a form. The manager reads the form
and puts the right papers on the doctor's desk. Then the doctor sees the patient.

| Clinic | Here | Calls the model? |
| --- | --- | --- |
| The blank form | `Route` | No |
| Receptionist | `Router` | Yes, once |
| Manager | `AnswerCustomer` | No, it is plain Ruby |
| Doctor | `SupportAgent` | Yes, in a loop with tools |

For the message about order 2:

1. `Router` answers `needs_order_data: true`, `needs_policy: true`.
2. `AnswerCustomer` sees `needs_policy` and runs `SearchPolicies` with the customer's message. It adds the three
   closest sections to the agent's instructions.
3. `SupportAgent` looks up the order with its own tools and answers from both.

For "Where is order 2?" the router says no policy is needed, so step 2 is skipped.

The important change is **who decides**. Before, the model chose whether to read the policy. Now it only answers
a yes/no question, and an `if` does the rest.

## What was built

```
app/agents/route.rb             the form: needs_order_data, needs_policy, summary
app/agents/router.rb            message in, filled-in form out
app/agents/answer_customer.rb   the way in: route, fetch the policies if needed, ask the agent
app/models/order.rb             late?: the estimated date has passed and nothing was delivered
app/services/get_order.rb       now also returns late and shipment_status
```

## Decisions and why

| Decision | Why |
| --- | --- |
| Two yes/no fields, not one label | A message can need an order and a policy at once. More in the [FAQ](../FAQ.md) |
| The router has its own chat without tools | It should only classify. Groq also rejects a request that has both a schema and tools |
| A new router for every message | A chat remembers. An earlier message could influence the next decision |
| Code fetches the policy | Once the router says yes, the step cannot be skipped |
| The agent keeps all its read tools | A wrong route must not block an order lookup. Stricter limits come with the write tools in lesson 9 |
| `needs_order_data` is not used yet | It follows from the row above: with every tool available, there is nothing to switch on |
| Ruby decides `late`, not the model | Comparing two dates has one right answer, so code should give it |

The cost is one extra model call for every message.

## What broke

- **The agent promised things it cannot do.** With the policy in front of it, it still wrote "I'll arrange it right
  away". It can only read. A prompt rule now says so, and tells it that a team member approves every replacement
  and refund. A rule makes this less likely, not impossible.
- **It got a date wrong.** Asked the same question twice, it once said that November 25 "has not yet passed". It
  was December 15. Asked directly, it knew today's date, so a missing date was not the cause. `get_order` now
  returns `late`, worked out in Ruby.
- **`late` alone was not enough.** In two of the next five runs the agent told the customer to wait. The parcel was
  late, but it also had a carrier exception, and the policy calls that combination lost. Those answers never
  mentioned the exception, so the agent probably did not call `get_shipment`. The tool calls of those runs were not
  recorded, so this is a likely cause and not a proven one. `get_order` now returns `shipment_status` as well, so
  one lookup gives both facts.
- **The free limit ran out.** Groq's free tier allowed 100 requests a day, and one customer message takes three or
  four. Repeating questions by hand used them up.

## Proof

**The router**, five messages, once each, all as expected:

| Message | Order data | Policy |
| --- | --- | --- |
| My parcel never came. It is order 2. What can you do? | yes | yes |
| Can I return order 2? | yes | yes |
| Where is order 2? | yes | no |
| How many days do I have to return something? | no | yes |
| Hi there | no | no |

**The answer to "My parcel never came. It is order 2. What can you do?"**

| Before | After |
| --- | --- |
| "I'll open an investigation with the carrier right away and keep you updated." | "Because the carrier reported an exception and the estimated delivery date has passed, the shipment is classified as lost [...] A team member will need to approve the replacement or refund before it's processed." |

The "after" answer is one run of the final version.

**Specs.** One example replays a recorded router reply for the lost parcel. Two check `AnswerCustomer` with a fake
router and agent, so they test the `if` and not the model. Four cover `late?` and two cover the new `get_order`
fields.

## Known gaps

- **One good run proves little.** Earlier versions also answered correctly most of the time. How often the final
  version is right is measured in lesson 10.
- **A wrong route is possible.** The schema guarantees the shape of the router's answer, not that it is correct. If
  it wrongly says no policy is needed, the agent can still search by itself, but nothing forces it to.
- **"Can I return order 2?" was still incomplete when last run.** Before `shipment_status` was added, the agent said
  to wait until the parcel arrives and did not say that it looks lost.
- **The router sees one message at a time.** A follow-up such as "and can I get a refund?" does not say which order
  it is about.
- **A rate limit stops the answer with an error.** Nothing catches it yet.

## Scope

This lesson makes sure the policy is read when the router asks for it. It does not make the agent's reasoning
correct, and the agent still only reads: refunds and replacements arrive with human approval in lesson 9.

## Learn more

- [FAQ](../FAQ.md): why `Route` replaced `Triage`, how routing differs from Code Mode, and why Ruby decides what
  is late
- [Lesson 6](06-rag-policies.md): how the policy search works
