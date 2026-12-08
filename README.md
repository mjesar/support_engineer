<h1 align="center">
  <img src="assets/readme/hero.svg" alt="AI Support Engineer: an AI support agent in Ruby on Rails, with RubyLLM and MCP, that investigates orders, searches company policies and asks a human before it acts" width="100%">
</h1>

<p align="center"><strong>A support agent that investigates customer problems, searches company policies, checks real order data, and takes safe actions only with human approval.</strong></p>

<p align="center">
  <a href="https://github.com/mjesar/support_engineer/actions/workflows/ci.yml"><img src="https://github.com/mjesar/support_engineer/actions/workflows/ci.yml/badge.svg" alt="CI status"></a>
  <img src="https://img.shields.io/badge/Ruby-4.0-CC342D?logo=ruby&logoColor=white" alt="Ruby 4.0">
  <img src="https://img.shields.io/badge/Rails-8.1-CC0000?logo=rubyonrails&logoColor=white" alt="Rails 8.1">
  <img src="https://img.shields.io/badge/PostgreSQL-database-4169E1?logo=postgresql&logoColor=white" alt="PostgreSQL">
  <img src="https://img.shields.io/badge/status-learning%20project-f59e0b" alt="Status: learning project">
</p>

<p align="center">Project page: <a href="https://mjesar.github.io/projects/support_engineer/">mjesar.github.io/projects/support_engineer</a> · Built by <a href="https://mjesar.github.io/">Mohammad Ali Jesar</a></p>

> **Status:** Lessons 1 to 6 of 14 are done: real and planted data, the first LLM call, four read tools the model chooses between, the agent loop written by hand, an MCP server that lets Claude use the same tools, and a search over the store's policies (RAG). Lesson 7 (routing between tools and policies) is next. This is a learning project, built step by step, not a finished product. The plan below describes where it is going, not what works today.

## The problem

Most AI support demos are chatbots that sound confident and guess. A real support case needs more than a fluent answer:

> "My order #2 has not arrived and it has been three weeks. If it is lost, please send a replacement."

To answer this correctly, a system has to look up the order, check the shipment, find the lost-package rule in the shipping policy, decide whether a replacement is allowed, and get a person to approve it before anything is changed. Then it has to cite where each fact came from.

Order 2 is real in this repo's data: the planted lost package, shipped with Jadlog, stuck at the Sao Paulo sorting center with a carrier exception. The same case runs through the diagram below, the Claude test questions and the planned evals.

This project builds that system, and measures whether it gets it right.

## What it will do

An agent that reasons and uses tools instead of answering from memory:

<p align="center">
  <img src="assets/readme/agent-loop.svg" alt="Diagram of the seven steps the agent takes for one support case: route, act, retrieve, decide, approve, execute and answer. The first four steps only read data. Approve and execute need a human to say yes. If the agent lacks facts it loops from decide back to act." width="100%">
</p>

<details>
<summary>Text version of the diagram</summary>

1. **Route:** decide what the message needs (order data, policy, or both).
2. **Act:** call read tools such as `get_order` and `get_shipment`.
3. **Retrieve:** search policy documents (RAG) for the relevant rule.
4. **Decide:** a replacement or refund is a write action, so it needs approval.
5. **Ask for approval:** a support person sees the proposed action with the evidence.
6. **Execute and audit:** the action runs and is written to an audit log.
7. **Answer:** the customer gets a reply that cites the order status and the policy section.

Steps 1 to 4 only read data, and if the agent does not have enough facts after deciding, it goes back to step 2 and calls more tools. Steps 5 and 6 change something, so a human has to say yes first.

</details>

Every step is traced, and each scenario is also an eval case with a known correct answer.

### Tools and permissions

Tools are plain Ruby classes. The agent and the MCP server only wrap them, so the same tools work from the chat, the approval screen and Claude.

| Tool | Type | Rule | Built |
| --- | --- | --- | --- |
| `get_order`, `get_shipment`, `get_customer`, `search_orders` | Read | Automatic | Yes (lesson 3) |
| `search_policies` | Read | Automatic | Yes (lesson 6) |
| `update_address` | Write, low risk | Automatic after a policy check | Lesson 9 |
| `create_return`, `create_replacement_order` | Write, high risk | Human approval | Lesson 9 |
| `issue_refund`, `cancel_order` | Write, high risk | Human approval and confirmation | Lesson 9 |

## What works today

The read tools answer real questions, from the agent in the Rails console and from Claude through MCP. On 2026-12-05, before the policy search existed, 16 test questions went to Claude through the connector, each with the answer the data supports written down first:

| Kind of question | Example | Result |
| --- | --- | --- |
| One tool | "Who is customer 1?" | Correct, from `get_customer` |
| Chained tools | "Customer 74977 says their package never arrived." | `search_orders`, then `get_shipment`: the planted lost package, stuck at the Sao Paulo sorting center |
| Boundaries | "Was order 92433 charged twice?" | Claude says it cannot check, because no tool exposes payments |

14 of 16 passed cleanly. The other two passed with a catch that exposed a real problem (older orders hidden behind the 10 newest, and planted dates drifting); both are written up in [the question list](docs/lessons/05-claude-test-questions.md), and the dates are fixed. These are hand-checked runs, not measured evals.

Since lesson 6, the agent and Claude also search the store's policies by meaning. The same question to Claude, before and after:

> "My final sale lamp arrived broken. Can I return it?"

| Without the policy search | With it |
| --- | --- |
| "I can't tell you whether you can return it, though." | "Yes. Normally you can't return a final sale item, but the store makes an exception when an item arrives damaged, faulty, or wrong" |

How it works, and what broke on the way: [lesson 6](docs/lessons/06-rag-policies.md).

## Quick start

About five minutes plus downloads, three of them the import. You need Ruby 4.0.10, PostgreSQL with [pgvector](https://github.com/pgvector/pgvector), [Ollama](https://ollama.com) and a free Kaggle account.

1. Download the [Olist dataset](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) and unzip it into `data/olist/`. The importer reads six of its files: customers, products, orders, order items, order payments and the category translation file. The files are not in the repo because of the dataset license.
2. Set up the app, load the data and plant the test scenarios:

```bash
bundle install
bin/rails db:create db:migrate
bin/rails data:import_olist
bin/rails data:plant_scenarios
```

The import prints how many rows each step kept and skipped (nothing is skipped on the full dataset):

```
15:40:47  importing customers
15:41:43  customers: 96096, lookup entries: 99441
15:41:43  importing products
15:41:57  products: 32951
15:41:57  importing orders
15:43:03  orders: 99441, skipped: 0
15:43:03  importing order items
15:43:22  order items: 112650, skipped: 0
15:43:22  importing payments
15:43:39  payments: 103886, skipped: 0
```

`data:plant_scenarios` generates a shipment for every order that reached a carrier, then edits five fixed orders so each tells one story with a known answer:

```
shipments: 97658
delayed shipment: order 1
lost package: order 2
return window closed: order 3
final sale item: order 4
duplicate charge: order 5
```

Each planted order gets a whole timeline (purchased, shipped, estimated, delivered) counted back from the day you run the task, so its story reads in order. Those dates are saved, not recalculated, so they drift as days pass: a package "delayed 13 days" today is delayed 43 days a month from now. Rerun `bin/rails data:plant_scenarios` before a demo or an eval run. It is safe to rerun: it plants on the same orders and does not stack extra duplicate charges.

3. Build the policy search index. Ollama turns each policy section into a vector on your machine, with no API key:

```bash
ollama pull nomic-embed-text
bin/rails policies:index    # policy chunks: 27
```

Run `policies:index` again after editing a file in [`policies/`](policies/README.md).

4. Check that everything works (the specs do not need Ollama):

```bash
bundle exec rspec    # 111 examples, 0 failures
```

For a quick try, `LIMIT=200 bin/rails data:import_olist` loads only 200 customers and their orders in under a minute. There is no chat or web screen yet, so there is nothing to open in a browser. The agent runs from the Rails console (lessons 2 and 3), and Claude can use the tools through MCP (below).

### Connect Claude (MCP)

All five read tools are also served over MCP at `/mcp` (lesson 5), so Claude can answer support questions with this data.

- **Locally:** `bin/rails s`, then check it with `curl` or [MCP Inspector](https://github.com/modelcontextprotocol/inspector) at `http://localhost:3000/mcp` (Streamable HTTP). Without a tunnel and without a token, no sign-in is needed.
- **From claude.ai:** Claude connects from Anthropic's servers, so `localhost` does not work. Start a tunnel (`ngrok http 3000`), then set two variables in `.env` and restart the server:

```bash
PUBLIC_HOST=your-subdomain.ngrok-free.app   # the tunnel's hostname, without https://
MCP_AUTH_TOKEN=...                          # generate with: openssl rand -hex 64
```

In claude.ai, add a custom connector with the URL `https://your-subdomain.ngrok-free.app/mcp`, Sign-in method **API key**, the token as the key, and **Send as: Authorization: Bearer**. The server refuses to start with a tunnel and no token, so it is never on the internet unprotected. Questions to try, with the expected answers: [docs/lessons/05-claude-test-questions.md](docs/lessons/05-claude-test-questions.md).

## Tech stack

| Area | Choice |
| --- | --- |
| App | Rails 8.1, Hotwire, Tailwind CSS |
| Database | PostgreSQL, pgvector |
| LLM library and provider | RubyLLM, Groq (free tier) |
| Embeddings | Ollama (local) |
| MCP | Official MCP Ruby SDK |
| Observability | OpenTelemetry, Langfuse |
| Evals | eval-ruby, rspec-agents |

Gems are added in the lesson that needs them, not all at once. The agent the app uses, `SupportAgent`, is a RubyLLM agent (since lesson 2), so changing provider is a config change. Lesson 4 also wrote the same loop by hand, talking to Groq through one small `LlmClient`; it is kept for learning and nothing depends on it.

## Roadmap

Three milestones, 14 lessons. Each lesson changes the same application and gets a Git tag (`lesson-01`, `lesson-02`, ...).

**Milestone 1: a working support agent**
1. A normal Rails app with real and planted data (no AI yet) **(done)**
2. First LLM call and structured output **(done)**
3. Tool calling with read tools **(done)**
4. The agent loop, written by hand **(done)**
5. MCP server and Claude connector **(done)**
6. RAG over policy documents **(done)**

**Milestone 2: quality and safety**

7. Routing: tools, RAG or both
8. Hybrid search and reranking
9. Write tools, permissions and human approval
10. Evals

**Milestone 3: advanced**

11. Multi-agent orchestration
12. Observability and cost tracking
13. Memory and context engineering
14. Feedback loop and deployment

## Data

Real public data makes the app believable, and planted scenarios give every eval a known answer.

- **Base data:** the Brazilian E-Commerce Public Dataset by Olist (Kaggle): customers, orders, items, products and payments.
- **Planted scenarios:** added by a seed script with a fixed random seed, so everyone gets the same data. First set: delayed shipment, lost package, return window closed, final sale item, duplicate charge.
- **Policies:** four fictional ones in [`policies/`](policies/README.md), with deliberate exceptions, because exceptions are where weak retrieval fails.

### Data model

Six tables hold the customers, orders, payments and shipments the agent will investigate. The full notes are in [docs/DATA_MODEL.md](docs/DATA_MODEL.md).

<p align="center">
  <img src="assets/readme/data-model.svg" alt="Diagram of the six database tables and how they relate: a customer places many orders, an order contains many order items that each point at a product, an order is paid by many payments and shipped as at most one shipment." width="100%">
</p>

<details>
<summary>Text version of the diagram</summary>

- A **customer** places many **orders** (one customer, zero or more orders).
- An **order** contains one or more **order items**. Each item points at one **product**, so `order_items` is the join table between orders and products (many to many).
- An order has zero or more **payments**. More than one is normal (a voucher plus a card).
- An order has zero or one **shipment**, enforced by a unique index on `shipments.order_id`.

`orders` is highlighted because every other table hangs off it, and every support case starts from an order.

</details>

**Click a table to open its model:**

<p align="center">
  <a href="app/models/customer.rb"><img src="assets/readme/tables/customers.svg" alt="The customers table. Opens app/models/customer.rb" width="31%"></a>
  <a href="app/models/order.rb"><img src="assets/readme/tables/orders.svg" alt="The orders table. Opens app/models/order.rb" width="31%"></a>
  <a href="app/models/order_item.rb"><img src="assets/readme/tables/order_items.svg" alt="The order_items table. Opens app/models/order_item.rb" width="31%"></a>
  <a href="app/models/product.rb"><img src="assets/readme/tables/products.svg" alt="The products table. Opens app/models/product.rb" width="31%"></a>
  <a href="app/models/payment.rb"><img src="assets/readme/tables/payments.svg" alt="The payments table. Opens app/models/payment.rb" width="31%"></a>
  <a href="app/models/shipment.rb"><img src="assets/readme/tables/shipments.svg" alt="The shipments table. Opens app/models/shipment.rb" width="31%"></a>
</p>

Dataset files are not committed. They live in `data/` (git-ignored) and are downloaded separately. Check each dataset's license on its own page before using it.

**Attribution:** the base data is the [Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce), licensed under [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/). It is used here for non-commercial learning only. This repository contains the import and seed code, not the data or a database built from it.

Customer messages for routing and evals (from Lesson 7) come from the [Bitext customer support dataset](https://huggingface.co/datasets/bitext/Bitext-customer-support-llm-chatbot-training-dataset), licensed under [CDLA-Sharing-1.0](https://cdla.dev/sharing-1-0/). The data file is not included here either.

## Scope

This is a learning project about building a reliable AI agent, not a complete support product. Real Shopify or BigCommerce integration, multi-modal input and new eval tooling are out of scope for now.

Today the agent only reads: nothing it does changes data (write tools arrive in lesson 9). It does not yet combine order data and policies reliably: asked about the lost order 2, it checked the shipment but did not search the policies (lesson 7). Its answers have not been measured beyond the hand-checked questions above; the evals come in lesson 10.

**Built on:** [RubyLLM](https://rubyllm.com) for the agent and tools, the [MCP Ruby SDK](https://github.com/modelcontextprotocol/ruby-sdk) for the server, [Groq](https://groq.com)'s free tier for the model, and the Olist and Bitext datasets credited above.

## More

- The full plan, with architecture, gems by lesson, data mapping and the evaluation plan: [docs/PROJECT_PLAN.md](docs/PROJECT_PLAN.md)
- The database tables and how they relate, as a diagram: [docs/DATA_MODEL.md](docs/DATA_MODEL.md)
- Lesson progress, decisions and what broke: [docs/lessons/01-data-model-and-import.md](docs/lessons/01-data-model-and-import.md)
- Lesson 2, the first LLM call: [docs/lessons/02-first-llm-call.md](docs/lessons/02-first-llm-call.md)
- Lesson 3, tool calling with read tools: [docs/lessons/03-read-tools.md](docs/lessons/03-read-tools.md)
- Lesson 4, the agent loop written by hand: [docs/lessons/04-agent-loop.md](docs/lessons/04-agent-loop.md)
- Lesson 5, an MCP server and Claude as a client: [docs/lessons/05-mcp-server.md](docs/lessons/05-mcp-server.md)
- Lesson 6, RAG over the store's policies: [docs/lessons/06-rag-policies.md](docs/lessons/06-rag-policies.md)
- Index of all documentation: [docs/README.md](docs/README.md)
- Where the code lives: this GitHub repo is the source of truth, and pull requests and issues are here. A read-only mirror is kept on [GitLab](https://gitlab.com/mjesar/support_engineer).
