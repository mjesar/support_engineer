# FAQ

Questions that came up while building, with short answers. New entries go at the bottom.

## What is the difference between an MCP client and an MCP server?

MCP (Model Context Protocol) is a shared language between AI apps and the tools they use. An MCP
**server** offers tools. An MCP **client** uses them. Because both sides speak the same protocol, any
client can talk to any server without custom code.

- **Server:** has the capabilities. It publishes a list of tools, each with a name, a description and
  an input schema, and runs one when asked.
- **Client:** has the model. It connects to a server, asks which tools exist, gives that list to the
  LLM, and when the model picks a tool it sends the call to the server and returns the result.

```
client (has the LLM)                      server (has the tools)
        │  "what tools do you have?"  →          │
        │  ← [get_order, list_products]          │
        │  "call get_order(id: 1)"    →          │
        │  ← { status: "shipped", ... }          │
```

Examples: Claude Desktop and MCP Inspector are clients. A server that exposes store data is a server.
An app can be both at once.

### How this relates to this project

RubyLLM's own tool calling is not MCP. A `RubyLLM::Tool` runs inside the Rails process, and only that
app can use it. RubyLLM's MCP code (`ruby_llm/mcp`) is a client only, so it can use someone else's
server but cannot publish tools.

| Where | Role | What happens |
| --- | --- | --- |
| Lesson 3 | neither | tools run in-process through RubyLLM, no protocol involved |
| Lesson 5 | server | the same Ruby tools are published with the `mcp` gem, so Claude and Inspector can call them |

This is why a tool is a plain Ruby class (for example `GetOrder`) with a thin wrapper per consumer:
one `RubyLLM::Tool` wrapper for the agent, and later one `MCP::Tool` wrapper for the server. The
logic is written once.

## If RubyLLM already has tool calling, why does Lesson 5 use the `mcp` gem?

They do two different jobs, in opposite directions.

- **RubyLLM tools** let your own app's model call your own code. The tool runs in the same process
  and nobody outside can see it.
- **An MCP server** lets someone else's AI app (Claude, MCP Inspector) call your code over the
  network. That needs an endpoint that speaks the MCP protocol: listing tools, calling them,
  sessions and authentication.

RubyLLM's MCP support (the `ruby_llm/mcp` code, checked in ruby_llm 2.1.0 on 2026-10-10) is a client
only. It can use tools from someone else's server, but it cannot publish yours. Publishing is what
the `mcp` gem does.

The standalone `ruby_llm-mcp` gem is the same client. Version 2.1.0 of `ruby_llm` already ships that
code, with a different setup style (a `RubyLLM::MCP` subclass passed to `chat.with_mcp`), so the
separate gem is likely not needed. Check its releases page before adding it.

## Can my own agent use a tool that is built as an MCP tool, and what does that cost?

Yes, but only through the MCP client and a running server. An `MCP::Tool` is not a `RubyLLM::Tool`,
so it cannot be handed to `chat.with_tools` directly.

```
agent ──(MCP client)──► your MCP server ──► MCP::Tool ──► your code
```

Whether RubyLLM can call an `MCP::Tool` class in the same process, without a transport, has not been
checked here. Do not plan around it.

Costs of going through MCP for tools that live in the same app:

- A network hop (HTTP or a subprocess) on every tool call, even though the code is local.
- A server has to be running for specs, the console and the agent.
- Harder tests and traces: the model, the client, the server and the tool are four layers.
- Authentication and sessions to manage, which in-process calls skip.
- Results are wrapped in an MCP response and unwrapped again, so types like dates become text twice.
- If the logic itself lives in the `MCP::Tool` class, the agent path depends on MCP too.

When it is the right choice: the tools live in a different service than the agent, several unrelated
clients need the same tools, or you want to test the agent against exactly what Claude sees.

## How does an agent use tools from someone else's MCP server?

The agent acts as an MCP client. In RubyLLM 2.x you describe the server in a `RubyLLM::MCP`
subclass and attach it to the chat or agent:

```ruby
class Linear < RubyLLM::MCP
  url "https://mcp.linear.app/mcp"
  bearer_token { user.linear_token }
end

chat.with_mcp(Linear)
```

RubyLLM lists the server's tools and offers them to the model like any other tool, over Streamable HTTP
or a local `stdio` process. Hosted servers usually need OAuth or a bearer token.

This project does not use it yet (checked 2026-10-10): the course plan has the MCP server side in
Lesson 5 and no lesson where the agent calls an outside server. The `ai_shop_assistant` project
does this against Shopify's Catalog API.

## What is `AgentTools` for in the hand-written agent loop?

It is the bridge between the model and the Ruby tool classes. The model only reads and writes text, so
two translations are needed, and `AgentTools` does both:

1. **Code to model.** `definitions` turns the tool wrapper classes into the JSON `tools` list that
   Groq expects (name, description, argument schema). It is sent with every request.
2. **Model to code.** `run(name, arguments)` takes the tool name the model asked for (`"get_order"`) and
   its parsed arguments, finds the matching tool and executes it.

It is also the allowlist. The model can only run the tools passed to `AgentTools.new`; an invented name
such as `delete_order` returns an error hash and nothing runs.

```
AgentLoop            keeps the messages, repeats until the model answers
  ├─ LlmClient       talks to Groq
  └─ AgentTools      lists the tools and runs them by name
       └─ GetOrderTool → GetOrder → database
```

The wrapper classes (`RubyLLM::Tool`) stay the only place that describes a tool, so the hand-written
loop and `SupportAgent` send the model identical tool descriptions. Only the declarations are reused;
the loop itself is hand-written. `AgentLoop` parses the raw `arguments` JSON string before calling
`run`, so `AgentTools` only ever sees a hash.

## What is an agent loop, and how does it work?

An agent loop is a `loop` around the model call. The model can only read and write text, so it cannot
look anything up itself. It asks for a tool, the code runs it, and the result goes back to the model.
This repeats until the model answers in plain text.

The model has no memory between calls, so the loop keeps the `messages` array (the context) and sends
all of it every time. Each round adds to it:

1. The user question is added.
2. The model replies with `tool_calls` (a request, no `content`) or with `content` (the answer).
3. The model's reply is added to `messages`, so the history stays complete.
4. For each tool call, the code runs the tool and adds a `tool` message. Its `tool_call_id` links the
   result to the request it answers, and its `content` must be a string (`result.to_json`).
5. The model is called again with the longer `messages`.

```
ask model → tool_calls? → yes → run tools, add results to messages → ask model again
                        → no  → the content is the answer, stop
```

The model decides how many rounds happen, which is what makes it an agent and not a fixed pipeline. A
normal LLM call is one round trip. An agent loop is many, with tool results in between.

The stop condition is "the reply has no `tool_calls`". Because the model controls it, the loop needs
safety rails: a step limit (with a stop reason), unknown tool names, and arguments that are not valid
JSON. Without a step limit, a model that keeps asking for tools loops forever.

Frameworks such as RubyLLM run this same loop inside `chat.ask`. Writing it by hand once (Lesson 4)
shows what they hide.

## Are safety rails and guardrails the same thing?

They overlap and people use the words loosely, but in this project they mean two layers.

**Safety rails** are technical limits that keep the agent loop from breaking. They do not judge what
the agent says. Examples: a step limit so the loop cannot run forever, an unknown tool name returning an
error instead of running something, and invalid JSON arguments being caught instead of crashing the
run. They matter even if the model behaves well, because it can still make mechanical mistakes.

**Guardrails** is the broader industry term for rules about content and behavior:

- Input checks: block prompt injection, detect personal data, refuse off-topic requests.
- Output checks: do not leak another customer's data, do not promise a refund the policy does not allow.
- Action limits: a human approves risky actions (the approval screen for write tools, Lesson 9).
- Permissions: the allowlist of tools, and read tools kept apart from write tools.

| | Safety rails | Guardrails |
| --- | --- | --- |
| Question | Can the loop run without breaking? | Should the agent say or do this? |
| Example | Stop after 5 steps | A refund over a limit needs approval |
| Where | Inside `AgentLoop` | Around it, and in tools, prompts and approval screens |

Guardrails include some safety rails: the `AgentTools` allowlist is both a loop-robustness feature and a
guardrail on what the model may do.

## Why write the agent loop by hand if RubyLLM already does it?

"Hand-written" means the loop is plain Ruby in this repo (`AgentLoop`), not hidden inside a library.
The result is the same. The difference is whether you can see it.

- **With RubyLLM:** `chat.ask(question)` runs the whole loop in one call. It sends the messages, sees
  `tool_calls`, runs the tool, adds the result and asks again until the model answers. The loop is
  there, but you never see it.
- **By hand (Lesson 4):** `AgentLoop` is the same loop in about 25 lines. We build the `messages`
  array, call Groq through Faraday, parse the arguments and add each tool result ourselves.

Reasons to write it once:

- **Understanding.** A hidden loop is hard to debug. After writing it, you know what a framework does
  when it misbehaves.
- **Interviews.** "How does an agent work?" is easy to answer when you have built the loop: what
  `tool_calls` looks like, why the reply goes back into the history, why a step limit is needed.
- **Failure modes.** Writing the safety rails (step limit, invalid JSON, unknown tool) shows why a
  framework needs them too.

It is not the better way for real work. From Lesson 5 on the project uses RubyLLM, which also handles
streaming, retries, structured output and several providers, none of which are worth rebuilding.

The lesson ends with a check: the same question goes through `AgentLoop` and through `SupportAgent`
(RubyLLM), and both should make the same tool calls. If they do, the framework is doing what the
hand-written loop does.

## Does the Claude connector (MCP) need RAG or text-to-SQL?

No. MCP is only the plug between Claude and our tools. It does not decide how a tool finds its data.

What sits behind each tool is a separate choice:

| Approach | What it is | In this project |
| --- | --- | --- |
| Plain tools | A fixed Ruby class runs a fixed query (`Order.find_by(id:)`) and returns a few named fields | Lessons 3 to 5: `GetOrder`, `GetCustomer`, `GetShipment`, `SearchOrders` |
| RAG | Search policy text by meaning (chunks, embeddings, pgvector) and return the best passages | Lesson 6: `SearchPolicies`, with an agent wrapper and an MCP wrapper like any other tool |
| Text-to-SQL | The model writes the SQL itself | Not used on purpose |

Why no text-to-SQL: the model could read any table or column (emails, addresses), write a slow or wrong
query, or in a write-enabled setup change data. With fixed tools, we choose exactly what the model can
see and do. The `GetOrder` service returns named fields only for this reason.

So for Lesson 5 the connector needs no RAG and no SQL generation. It exposes the same four tools. When
RAG arrives in Lesson 6, it is just one more tool behind the same plug.

## What is the difference between a stateless and a stateful MCP transport?

It is about whether the server remembers a client between requests.

- **Stateful (the default):** the first request (`initialize`) creates a session. The server returns a
  session id, the client sends it with every later request, and the server keeps the session in memory.
  A session lets the server send messages to the client on its own, for example progress updates or a
  question back to the user in the middle of a tool call.
- **Stateless:** no session. Every request carries everything it needs and is answered on its own.

An analogy: a stateful server is a waiter who remembers your table; a stateless one is a counter where
every order is a new ticket.

This project uses stateless mode, because its read tools need nothing remembered between calls, and
because sessions kept in memory break in two common situations. Puma usually runs several worker
processes, so a session created in one is unknown in the next. And in development, a restart or reload
empties memory. Stateless mode avoids both with one setting:

```ruby
MCP::Server::Transports::StreamableHTTPTransport.new(server, stateless: true, enable_json_response: true)
```

`enable_json_response: true` is a separate choice: the reply is one JSON body instead of a server-sent
event stream. A stream helps for long tool calls that report progress; ours take milliseconds.

Switch to stateful when the server needs to talk to the client on its own, and then keep sessions
somewhere all processes can see.

## Why does the MCP server use a shared token instead of OAuth?

The MCP specification's answer for remote servers is OAuth 2.1. The server publishes where its
authorization server is (`/.well-known/oauth-protected-resource`), the user signs in there in a
browser, and the client gets a short-lived token for that user. claude.ai, Claude Desktop, Claude Code
and MCP Inspector all support it.

| | Shared token (this project now) | OAuth 2.1 |
| --- | --- | --- |
| Who is calling | "someone with the key" | a specific user |
| Expiry | never; rotated by hand | short-lived, refreshed automatically |
| Revoke one caller | change the key for everyone | revoke that user's access |
| Needs | one environment variable | an authorization server and users who can sign in |

OAuth needs users, and this app has none until lesson 9 (the approval screen). Until then, a shared
token is honest protection for a personal development server: claude.ai sends it as
`Authorization: Bearer <token>` (Sign-in method "API key"), and the `mcp` gem checks it through
`token_verifier:` before any tool runs. The same `token_verifier:` hook accepts an OAuth verifier
later (the gem ships `JWTVerifier` and `IntrospectionVerifier`), so the switch does not change the
transport setup.

The server also refuses to start when a tunnel is set without a token, so it can never be on the
internet unprotected by accident.

## How does Claude decide which of our tools to call?

Claude never sees our Ruby code. When it connects, it asks `tools/list` and gets three things per tool:
the **name**, the **description** and the **input schema**. Everything it knows about a tool comes from
that text.

So the description is both an instruction and documentation:

- It says what comes back ("name, city and state"), so Claude does not expect an email address.
- It says what does not come back and where to go instead ("use search_orders to list a customer's
  orders").
- It corrects a misleading name ("takes the order id, not a shipment id").
- It suggests a workflow ("use it when the customer does not know their order id, then call
  get_order").

In this project's Claude test, nobody told Claude to search a customer's orders before checking a
shipment. The `search_orders` description suggested it, and Claude chained `search_orders`, `get_order`
and `get_shipment` on its own.

When Claude picks the wrong tool or sends odd arguments, the fix usually belongs in the description, not
in the code. The schema matters too: the `mcp` gem rejects arguments that do not match it before our
code runs.

## What are MCP tool annotations, and do they make a tool safe?

Annotations are hints a tool gives the client about its risk:

| Annotation | Meaning |
| --- | --- |
| `read_only_hint` | the tool changes nothing |
| `destructive_hint` | it may delete or overwrite data (only meaningful when it is not read-only) |
| `idempotent_hint` | calling it twice has the same effect as once, so a retry is safe |
| `open_world_hint` | it reaches outside systems, such as the web or email |

Clients use them to decide what to show and when to ask the user. claude.ai, for example, groups
read-only tools together. If a tool declares nothing, the `mcp` gem assumes the worst: destructive, not
idempotent, open world.

They do **not** make anything safe. A server can lie, and a client can ignore them, so the specification
tells clients not to trust annotations from servers they do not trust. Safety has to be enforced on the
server: here, only read tools are in the `TOOLS` allowlist, and the write tools in lesson 9 will need an
approval checked in Ruby, whatever the client does.

## What is chunking, and why not embed the whole document?

Chunking means cutting a long document into small pieces, so a search can return just the piece it needs. It
is like opening a cookbook at one recipe instead of reading the whole book.

| Chunk size | What goes wrong |
| --- | --- |
| Whole file | Many topics blur into one vector, and the model has to read everything to find one rule |
| One sentence | The context is lost: "The 14 days apply to members too." means nothing alone |
| One section | One topic with its full rule. This is what `PolicyChunker` does |

Sections work here because the policies have clear headings. Text without headings is often cut every few
hundred words, with some overlap so a rule is not split in half.

## Why does RAG need a second model?

The two models do different jobs. An **embedding model** turns text into numbers, so texts with a similar
meaning can be found. A **chat model** reads text and writes an answer.

| Job | In this project |
| --- | --- |
| Find the right policy section | `nomic-embed-text`, run locally by Ollama |
| Read it and answer | `openai/gpt-oss-120b` on Groq, or Claude through MCP |

pgvector does not create the numbers. It stores and compares them. Policies and questions must go through the
same embedding model, so changing the model means running `bin/rails policies:index` again, and a migration
if the new vectors have a different size.

## Does RAG stop the model from inventing answers?

It helps, but not by itself. A vector search always returns its closest results, even when none of them
answers the question. Asked about price matching, which no policy mentions, our agent got three unrelated
sections and answered "We don't offer price-matching". It sounded right and was invented.

Three things help:

- **A prompt rule:** if the sections do not answer the question, say so. This fixed the case above.
- **Naming the source**, so a person can check the rule.
- **Evals** with questions the documents do not answer, because one good reply proves little (lesson 10).

A fixed score cut-off did not work: a wrong section can score almost as high for one question as the right
section does for another.

## Why did lesson 7 replace `Triage` with `Route`?

Lesson 2's `Triage` put each message under one label (`order_status`, `refund`, `complaint` or `other`), and
`NextStep` turned that label into one action. Lesson 7's `Route` asks two separate yes/no questions instead:
does the message need order data, and does it need the store's policies?

- **A message can need both.** "My parcel never came. It is order 2. What can you do?" is about an order and
  about the lost-parcel rule at the same time. One label could not say that, and in lesson 6 the agent looked
  up the order but skipped the policy.
- **Each answer is something the code acts on.** If `needs_policy` is true, the code fetches the policy
  sections. A label like `complaint` needed a second class (`NextStep`) to mean anything.
- **One file instead of two that must agree.** `Triage` and `NextStep` had to list the same labels, and a spec
  existed only to catch them drifting apart. `Route` has no mapping to keep in step.
- **Small questions are easier for the model.** Each field carries a description that says exactly when it is
  true, so the model answers two narrow questions instead of picking one of four broad labels.

The lesson: a router should output decisions the code acts on, not a label that describes the message. What
was given up is the `complaint` signal for a human handoff. If lesson 9 needs it, it comes back as another
yes/no field the code acts on.

## Is the router the same idea as Cloudflare's Code Mode?

No. They differ in what the AI produces and who decides the next step.

| | What the AI produces | Who decides what happens next |
| --- | --- | --- |
| **Routing** (`Router`) | A filled-in form: two yes/no answers and a summary | Our Ruby code |
| **Tool calling** (`SupportAgent`) | One or more tool requests, then it reads the results | The AI, step by step |
| **Code Mode** | A small program that calls the tools | The program the AI wrote, run in a sandbox |

Code Mode helps when a task needs many tool calls. The program can pass one tool's result straight to the next,
so the results do not all have to go back through the model. The cost is a safe sandbox for running code
the AI wrote.

This project does not need it: there are five small read tools and most questions use one to three of them.
Routing solves a different problem, which is making sure a needed step (reading the policy) is never forgotten.

## Why does Ruby decide that an order is late, and not the model?

Because the question has one right answer, and code gives it every time. An order is late when its estimated
delivery date has passed and it was not delivered. That is one line of Ruby.

The model usually got it right, but not always. Asked about the same order twice, it once said that November 25
"has not yet passed" when it was December 15. It knew today's date when asked directly. It still compared the two
dates wrongly, and told the customer to wait for a parcel that was lost.

So `get_order` returns `late: true`, and the model only has to read it. It also returns `shipment_status`, because
the policy needs both facts: late plus a carrier exception means lost.

A useful split:

| Leave to code | Leave to the model |
| --- | --- |
| Dates, sums, counts, permissions | Understanding what the customer wants |
| Anything with one right answer | Choosing words, explaining a rule |

The router follows the same idea. The model judges what a message needs, and code makes sure it happens.
