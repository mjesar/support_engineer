# Lesson 5: an MCP server, and Claude as a client

Lessons 3 and 4 gave our own agent four read tools. This lesson publishes the same four tools over MCP
(Model Context Protocol), so an AI app we did not write can use them. Claude connects from claude.ai as a
custom connector, picks tools from their descriptions alone, and answers support questions with our data.
No tool logic changed: each MCP tool is a thin wrapper around the service the agent already calls.

Last updated: 2026-12-05

## Status

- [x] The official `mcp` gem (1.13.0)
- [x] Four `MCP::Tool` wrappers, with the same names the agent uses
- [x] Console proof: the server answers `tools/list` and `tools/call` without any HTTP
- [x] `SupportMcpServer`: the tool allowlist and a stateless Streamable HTTP transport, mounted at `/mcp`
- [x] A tunnel (ngrok), allowed by Rails and by the transport
- [x] A shared bearer token, required whenever the server is reachable from outside
- [x] Read-only annotations, so Claude can run the tools without asking each time
- [x] MCP Inspector and Claude connected; 16 test questions run
- [x] Specs: 34 examples for the tools, the token check, the server rules and the `/mcp` route
- [ ] Pull request merged and tag `lesson-05`

## Two clients, one set of services

<p align="center">
  <img src="../../assets/readme/two-clients.svg" alt="Diagram of two clients using the same services. Inside the Rails app, the support agent calls RubyLLM tools such as GetOrderTool directly. From outside, Claude on claude.ai sends POST /mcp with a bearer token through an ngrok tunnel; the MCP transport checks the host, the token and the arguments, then an MCP tool such as GetOrderMcpTool runs. Both kinds of tool are thin wrappers that call the same services, GetOrder, GetCustomer, GetShipment and SearchOrders, which read PostgreSQL." width="100%">
</p>

Both wrappers carry only a name, a description and a schema. The services are the one place that decides
what data leaves the app, so a fix there (for example a currency next to prices) reaches the agent and
Claude at once.

## How a request travels

<details>
<summary>Text version, step by step</summary>

```
claude.ai (Anthropic's servers)
   │  POST https://<tunnel>.ngrok-free.app/mcp
   │  Authorization: Bearer <MCP_AUTH_TOKEN>
   ▼
ngrok tunnel ──► Rails on localhost:3000
   ▼
1. Rails host check        config.hosts allows any *.ngrok-free.app
   ▼
2. mount "/mcp"            routes hand the request to the transport (no controller)
   ▼
3. Transport checks        Host must be PUBLIC_HOST or localhost (DNS rebinding protection)
                           Bearer token checked by McpTokenVerifier
                           arguments checked against the tool's input schema
   ▼
4. MCP::Server             finds the tool by name in SupportMcpServer::TOOLS
   ▼
5. GetOrderMcpTool.call    wraps the service, nothing else
   ▼
6. GetOrder.call           the same service the agent uses (lesson 3)
   ▼
   JSON-RPC result back: { content: [{ type: "text", text: "{...}" }], isError: false }
```

</details>

Each layer can refuse a request, and each refuses with a different answer, which made debugging quick:

| Refused by | Response |
| --- | --- |
| Rails host check | `403`, an HTML page ("Blocked hosts" in the log) |
| Transport host check | `403`, JSON `Invalid Host header` |
| Token check | `401` with `WWW-Authenticate: Bearer` |
| Unknown tool | JSON-RPC `error`, code `-32602`, "Tool not found" |
| Wrong argument type | a `result` with `isError: true`, "value at /order_id is not an integer" |
| Service | a `result` with `isError: true`, for example "Order 7 has no shipment" |

The last three differ on purpose. An unknown tool means the request itself was wrong, so it is a protocol
error. A bad argument or a missing order is a failed tool call, so the model gets a readable message and
can correct itself.

## What was built

```
app/mcp_tools/get_order_mcp_tool.rb       get_order, wraps GetOrder
app/mcp_tools/get_customer_mcp_tool.rb    get_customer, wraps GetCustomer
app/mcp_tools/get_shipment_mcp_tool.rb    get_shipment, wraps GetShipment
app/mcp_tools/search_orders_mcp_tool.rb   search_orders, wraps SearchOrders
app/mcp_tools/support_mcp_server.rb       the tool allowlist, the transport and its settings
app/mcp_tools/mcp_token_verifier.rb       checks the shared bearer token
config/routes.rb                          mount SupportMcpServer.rack_app => "/mcp"
config/environments/development.rb        allow any ngrok subdomain
spec/mcp_tools/, spec/requests/mcp_spec.rb
```

Every MCP tool has the same shape: `tool_name`, `description`, `annotations`, `input_schema` and a
`self.call` that runs the service and wraps the result. The descriptions are copied from the
`RubyLLM::Tool` wrappers, so the agent and Claude read the same words.

## Design decisions

| Decision | Choice | Why |
| --- | --- | --- |
| Where tool logic lives | in the services; MCP tools only wrap them | One fix reaches both the agent and Claude. Nothing in `app/mcp_tools/` decides what data is returned. |
| Tool names | set with `tool_name` to match the agent (`get_order`) | The gem would derive `get_order_mcp_tool` from the class name, and descriptions that say "use search_orders" would point at nothing. |
| Which tools are visible | the `TOOLS` constant, an explicit allowlist | A tool reaches Claude only by being added there. A spec checks the list. |
| Transport | Streamable HTTP, `stateless: true`, `enable_json_response: true` | Read tools need no session. Stateful sessions live in process memory, which breaks across Puma workers and code reloads. Plain JSON is easier to read in curl and logs than an event stream. |
| Mounting | `mount` the transport as a Rack app | The transport already speaks HTTP. A controller would add a layer and the CSRF check, which does not apply to Claude. |
| Tunnel host | Rails allows any `*.ngrok-free.app`; the transport allows only `PUBLIC_HOST` | A new tunnel URL needs no Rails change, while the transport still rejects any host but ours. |
| Authentication | a shared token sent as `Authorization: Bearer`, checked through the gem's `token_verifier:` | Standard header, already used by the shop_mcp_server project, so one claude.ai connector serves both. The gem parses the header and answers with the standard `401`; our class only compares the token. |
| No token | the app refuses to build the server when `PUBLIC_HOST` is set without `MCP_AUTH_TOKEN` | A server reachable from the internet must never run open by accident. Locally, without a tunnel, it stays open for curl and Inspector. |
| Annotations | `read_only_hint: true`, `destructive_hint: false`, `idempotent_hint: true`, `open_world_hint: false` | The gem's defaults assume the worst (destructive, open world). These are true for all four tools, and claude.ai groups them as read-only. |
| OAuth 2.1 | not yet | It is the standard for MCP servers, but it needs users who can sign in. Users arrive in lesson 9. |

## What broke

- **Two host checks, one after the other.** The first request through ngrok got "Blocked hosts" from
  Rails. Allowing the host there was not enough, because the transport has its own host check
  against DNS rebinding and answered `403 Invalid Host header`. Both now read the tunnel host.
- **A custom header, then the standard one.** claude.ai's "extra header" list did not offer
  `Authorization`, only approved names such as `x-auth-token`. The gem's token check reads only
  `Authorization: Bearer`, so a small Rack middleware was written for `x-auth-token`. The next screen
  showed that bearer tokens had moved to "Sign-in method: API key". The middleware was deleted before it
  was committed, and the gem's `token_verifier:` does the job.
- **The tool list is fixed when the server boots.** Routes build the server once, so a changed tool
  needs a restart of `rails s`, and claude.ai needs a reconnect to read the new `tools/list`.
- **One ngrok domain for every project.** The free plan has one static domain, and claude.ai allows one
  connector per URL. The connector now has a generic name, and whichever project the tunnel points at
  answers it.

Claude also found bugs that are outside this lesson. They are fixed on their own branches before
lesson 6:

- **Prices have no currency.** `price: 23.4` reached Claude as "$23.40", but Olist prices are Brazilian
  reais (R$). Fixed 2026-12-08: `GetOrder` returns `currency: "BRL"` next to each price, and Claude now
  answers "118.70 BRL" for order 2.
- **Planted dates mix years.** The scenario task moves shipping dates to the seeding day but keeps
  Olist's 2018 purchase dates, so Claude reported an order "shipped eight years after it was bought".
  The relative dates also go stale: order 3 was 40 days past delivery when seeded and 99 days by the
  test run, so the return-window case no longer tests the 30-day boundary.
- **The newest 10 orders can hide the relevant ones.** `search_orders` lists the 10 newest orders, and
  for customer 14105 the two problem orders were older. Only `total: 17` hinted that more existed.

## Proof

**Console, no HTTP.** `MCP::Server#handle_json` answered `tools/list` with the four tools, ran
`get_customer`, rejected `delete_everything` with "Tool not found", and rejected `customer_id: "abc"`
before the Ruby code ran.

**curl and MCP Inspector.** `tools/list` over HTTP on `localhost:3000/mcp`, then every tool clicked
through in Inspector over the tunnel, including the error cases.

**Claude.** In a fresh claude.ai chat, three questions tested whether Claude picks the right tools from
the descriptions alone:

| Question | Tools used | Result |
| --- | --- | --- |
| What's the status of order 11695? | `get_order` (inferred from the answer) | Correct dates and item; price shown in $ |
| Customer 74977 says their package never arrived. | `search_orders`, then `get_order` and `get_shipment` for order 2 | Found the planted lost package (carrier exception, Sao Paulo sorting center) and suggested a carrier claim |
| Where is the package for order 7? | `get_order` (inferred from the answer) | "Never shipped", no invented tracking number |

Nobody told Claude to look up the customer's orders before checking a shipment. The description of
`search_orders` says to use it when the order id is unknown, and that was enough.

For the second question the answer cites the order's item and the shipment, so all three tools ran.
Then all 16 questions in [05-claude-test-questions.md](05-claude-test-questions.md) were run through the
connector: 14 pass, one passes only with extra filtered calls (the hidden older orders), and one passes on
the data but shows the date drift. Every boundary held: no email address, no payment data, no write
action, no "list all orders".

**Specs.** 34 examples, 99 in the whole suite:

- each MCP tool: its name, its schema, the read-only annotation, the same result as its service, and
  `isError` on a failure
- `McpTokenVerifier`: the right token, a wrong one, and one that only starts with the right characters
- `SupportMcpServer`: exactly four tools listed; `401` without a token, with a wrong one and without the
  `Bearer` prefix; `200` with the right one; a refusal to build with a tunnel and no token; `403` for
  another ngrok subdomain
- one request through the real Rails stack, which proves `/mcp` is mounted

With the token check switched off, the five auth specs failed, so they test what they claim to.

## Known gaps

- One shared token for every caller: no per-user identity, no expiry, and revoking it means changing it
  for everyone. OAuth 2.1 replaces it once there are users (lesson 9).
- The tool list is read once per boot.
- The connector only works while the laptop, `rails s` and ngrok are running.
- `search_orders` can hide older orders behind the newest 10.

## Scope

This lesson shows that one set of Ruby services can serve two different clients, our agent and Claude,
without duplicating logic. It does not measure how often Claude picks the right tool across many
questions; that is the job of the evals in lesson 10.

## Learn more

- [FAQ](../FAQ.md): MCP client versus server, stateless versus stateful transports, a shared token versus
  OAuth, how Claude chooses a tool, and what annotations are
- [05-claude-test-questions.md](05-claude-test-questions.md): the 16 test questions and their results
- [Lesson 3](03-read-tools.md): the four services these tools wrap
- [MCP Ruby SDK](https://ruby.sdk.modelcontextprotocol.io) and the
  [MCP specification](https://modelcontextprotocol.io/specification)
