# Lesson 6: RAG over the store's policies

Asked what order 2 cost, Claude added that the item "can be returned", without ever seeing a return policy. This lesson
gives the model the rules to read. RAG (retrieval-augmented generation) means: find the right text first, then
let the model answer from it. A new tool, `search_policies`, does the finding, for our agent and for Claude.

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

```
Once, with bin/rails policies:index

  policies/*_policy.md  →  PolicyChunker  →  TextEmbedder  →  policy_chunks
  4 files                  27 sections       768 numbers      text + vector,
                                             per section      in Postgres

For every question

  "Can I return     →  TextEmbedder  →  3 closest sections  →  the model answers
   opened perfume?"    768 numbers      (pgvector)             from their text
```

An embedding is a list of numbers that works like coordinates for meaning: texts about the same thing land
close together. That is how "my parcel never came" finds "Lost packages" without sharing a word with it.

The vectors are only used for finding. The model reads the original policy text, never the numbers.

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

**Order 2, through the connector.** `get_shipment` returned the carrier exception, `get_order` the passed
delivery date, and `search_policies` the lost package rule: a free replacement, approved by a team member.
The tools supply the facts and the policy supplies the rule.

**Specs.** 11 examples cover the chunker, the search and both wrappers. The search spec uses hand-made
vectors, so Postgres does the real ranking and CI does not need Ollama. It does not test whether the model
understands meaning.

## Known gaps

- The agent told a customer they could return order 2, which is lost and never arrived. It read the order and
  the policy but not the shipment. Choosing the right mix of tools is lesson 7.
- Search is by meaning only. Adding keyword search for exact terms is lesson 8.
- These are hand-checked runs, once each. How often the answers are right is measured in lesson 10.
- `nomic-embed-text` is documented to work best with a prefix on each text (`search_document: ` and
  `search_query: `). On eight test questions, leaving it out ranked slightly better. The evals should decide.
- Editing a policy does nothing until `bin/rails policies:index` runs again.

## Scope

This lesson shows that the agent and Claude can find a store rule by meaning and answer from its text. The
policies are fictional and few. Large or messy documents, such as PDFs and tables, need other ways to chunk.

## Learn more

- [FAQ](../FAQ.md): what chunking is, why a second model is needed, and whether RAG stops invented answers
- [`policies/README.md`](../../policies/README.md): the planted orders, and the questions that need an exception
- [pgvector](https://github.com/pgvector/pgvector) and [neighbor](https://github.com/ankane/neighbor)
