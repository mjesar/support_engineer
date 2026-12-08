# Lesson 6: RAG over the store's policies

The customer of order 2 writes: "my parcel never came". The agent can see the order and the shipment, but not
the store's rules. Should it ask the customer to wait, send a replacement or refund the order? Without the
rules it can only guess.

This lesson puts the rules on a **map of meaning**, where texts about the same thing sit close together. To
answer a question, find its place on the map and read what is nearby. This is called RAG (retrieval-augmented
generation): find the right text first, then let the model answer from it.

Last updated: 2026-12-08

## Status

- [x] Four fictional policies with deliberate exceptions, in [`policies/`](../../policies/README.md)
- [x] pgvector enabled with the `neighbor` gem, and a Postgres image with pgvector in CI
- [x] Ollama running `nomic-embed-text` locally, called through RubyLLM
- [x] `PolicyChunker`: one chunk per `##` section, 27 in total
- [x] `bin/rails policies:index`: rebuilds the `policy_chunks` table, safe to rerun
- [x] `SearchPolicies`: the three closest sections for a question
- [x] Wrappers for the agent (`SearchPoliciesTool`) and for Claude (`SearchPoliciesMcpTool`)
- [x] A prompt rule: name the policy, and say so when no policy answers
- [x] Specs: 11 new examples, none of which needs Ollama
- [ ] Pull request merged and tag `lesson-06`

## How it works

### 1. Cut the policies into sections

The answer for order 2 is a few lines inside a long shipping policy. So `PolicyChunker` cuts the four policy
files at every `##` heading, which gives 27 sections. Each one holds a single topic, such as "Lost packages".

### 2. Give each section a place on the map

A city has coordinates, and from those you can tell that two cities are close. An embedding does the same for
meaning. Two numbers are enough for a city; here, a section gets 768. Ollama runs the model that works them
out, and Postgres stores them next to the section's text.

### 3. Put the question on the same map

"My parcel never came" goes through the same model and gets its own 768 numbers. Then pgvector finds the
three nearest sections.

<p align="center">
  <img src="../../assets/readme/policy-map.svg" alt="Diagram of RAG as a map of meaning, drawn from real distances. The question, my parcel never came, is in the centre. Of 27 policy sections, three are inside the circle: Late deliveries, Marked as delivered but not received, and Lost packages. The carrier exception on order 2 shows that Lost packages applies." width="100%">
</p>

<details>
<summary>Text version</summary>

- **Once:** 4 policy files, cut into 27 sections by `PolicyChunker`, turned into 768 numbers each by Ollama,
  stored in the `policy_chunks` table in PostgreSQL.
- **Every question:** "my parcel never came" goes through the same Ollama model and lands in the centre of the
  map. The nearest sections are Late deliveries (0.33), Marked as delivered but not received (0.33) and Lost
  packages (0.34). The next nearest is at 0.43. These are cosine distances, so lower is closer.
- **Then:** the shipment of order 2 has a carrier exception, so Lost packages is the one that applies: a free
  replacement, once a team member approves.

</details>

### 4. Let the facts pick the rule

The three sections are almost tied, and they should be: from the customer's words alone, the parcel could be
late, lost or left with a neighbour. The shipment settles it. `get_shipment` shows a carrier exception and
`get_order` shows that the delivery date has passed, which is how the policy defines a lost parcel.

So the map finds the rules that might apply, and the order's data decides between them. The numbers are only
for finding: the model reads the original policy text.

## What was built

```
policies/                                 the four policies, and the answers they should lead to
app/rag/policy_chunker.rb                 one policy file in, one hash per section out
app/rag/text_embedder.rb                  text in, vector out (Ollama)
app/models/policy_chunk.rb                source, heading, content and a vector(768)
lib/tasks/policies.rake                   rebuilds the table from the files
app/services/search_policies.rb           question in, the three closest sections out
app/tools/search_policies_tool.rb         what our agent sees
app/mcp_tools/search_policies_mcp_tool.rb what Claude sees
```

## Decisions and why

| Decision | Why |
| --- | --- |
| One chunk per section | A whole file mixes eight topics into one blurry vector. A single sentence loses its context ("The 14 days apply to members too.") |
| The file title and heading are part of the embedded text | "Return window" alone does not say which policy it belongs to |
| Return three sections, not one | The rule and its exception often sit in different sections. With one result, a broken final sale lamp could get the rule without the exception's details |
| Ollama, not a hosted API | Free and without rate limits, which matters because every question needs its own embedding. The cost: a deployed app needs Ollama too |
| The distance is not sent to the model | It ranks sections within one question. It does not say whether a section answers it |
| No vector index | Postgres compares 27 rows almost instantly. An index pays off with many thousands |
| The task embeds first, then replaces the rows in a transaction | If Ollama is off or a save fails, the old index stays |

## What broke

- **The agent turned silence into a "no".** Asked about price matching, which no policy mentions, it said "We
  don't offer price-matching". A vector search always returns its closest sections, even when none fits. A
  prompt rule fixed it: if the sections do not answer the question, say so.
- **No score works as a cut-off.** In a first test with two policies, the wrong one scored 0.56 for one
  question and the right one 0.60 for another, so "above 0.55 is a match" would have failed.
- **Claude kept its old tool list.** The server offered five tools, but claude.ai still knew four until the
  connector was reconnected.
- **The new tool and the new prompt each broke two recorded specs.** VCR matches on the request body, which
  includes both. That is intended: an old answer must not hide a changed agent. Delete the cassettes and
  rerun to record new ones.

## Proof

**Claude, before and after.** The same question in claude.ai: "My final sale lamp arrived broken. Can I return
it?"

| Without `search_policies` | With it |
| --- | --- |
| "I can't tell you whether you can return it, though." | "Yes. Normally you can't return a final sale item, but the store makes an exception when an item arrives damaged, faulty, or wrong" |

The second answer gave the right steps (report within 7 days, send a photo, choose a replacement or a refund).
It also added advice that is not in the policy, such as photographing the box.

**Our agent**, in the Rails console:

| Question | Answer |
| --- | --- |
| Can I return opened perfume? | No, once the seal is broken. It named the returns policy, "Hygiene items" |
| My final sale lamp arrived broken. Can I return it? | Yes, if reported within 7 days with a photo (run before the prompt rule) |
| Do you price match other stores? | "I couldn't find a policy that addresses price-matching other stores" |

**Order 2, through the connector.** Called one by one, `get_shipment` returned the carrier exception, `get_order`
the passed delivery date, and `search_policies` the lost package rule. Everything the answer needs is there.
Our own agent does not collect it all yet (see the first known gap).

**Specs.** 11 examples cover the chunker, the search and both wrappers. The search spec uses hand-made
vectors, so Postgres does the real ranking and CI does not need Ollama. It does not test whether the model
understands meaning.

## Known gaps

- **Our agent does not yet combine facts and rules reliably.** Told "My parcel never came. It is order 2. What
  can you do?", it read the order and the shipment but never searched the policies. It then offered to open an
  inquiry with the carrier, which it has no tool for. Asked about returning order 2, it did the opposite: it
  read the policy but not the shipment, and allowed a return of a parcel that never arrived. Choosing the right
  mix of tools is lesson 7.
- Search is by meaning only. Adding keyword search for exact terms is lesson 8.
- These are hand-checked runs, once each. How often the answers are right is measured in lesson 10.
- `nomic-embed-text` is documented to work best with a prefix on each text (`search_document: ` and
  `search_query: `). On eight test questions, leaving it out ranked slightly better. The evals should decide.
- Editing a policy does nothing until `bin/rails policies:index` runs again.

## Scope

This lesson shows that the agent and Claude can find a store rule by meaning and answer from its text. The
policies are fictional and few, and the agent does not always search them when it should. Large or messy documents, such as PDFs and tables, need other ways to chunk.

## Learn more

- [FAQ](../FAQ.md): what chunking is, why a second model is needed, and whether RAG stops invented answers
- [`policies/README.md`](../../policies/README.md): the planted orders, and the questions that need an exception

**Built on:** [pgvector](https://github.com/pgvector/pgvector) for the vector search,
[neighbor](https://github.com/ankane/neighbor) to use it from ActiveRecord, [Ollama](https://ollama.com) to run
[nomic-embed-text](https://ollama.com/library/nomic-embed-text), and [RubyLLM](https://rubyllm.com) to call it.
The step-by-step explanation follows the style of Chris Olah's
[Understanding LSTM Networks](https://colah.github.io/posts/2015-08-Understanding-LSTMs/).
