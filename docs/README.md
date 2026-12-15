# Documentation index

Everything that explains how this project is built and why. Start with the plan, then read the
lesson pages in order.

| Page | What it is for |
| --- | --- |
| [PROJECT_PLAN.md](PROJECT_PLAN.md) | The whole project: scenario, architecture, stack, tools and permissions, 14 lessons, evaluation plan. |
| [DATA_MODEL.md](DATA_MODEL.md) | The database as a diagram, why each table looks the way it does, and where its data comes from. |
| [FAQ.md](FAQ.md) | Short answers to questions that came up while building, such as MCP client versus server. |
| [lessons/01-data-model-and-import.md](lessons/01-data-model-and-import.md) | Lesson 1: progress checklist, decisions, what broke and measured results. |
| [lessons/02-first-llm-call.md](lessons/02-first-llm-call.md) | Lesson 2: Groq through RubyLLM 2.x, the agent and its prompt, testing with recorded calls. |
| [lessons/03-read-tools.md](lessons/03-read-tools.md) | Lesson 3: four read tools, how data reaches the agent (diagram), design decisions, what broke. |
| [lessons/04-agent-loop.md](lessons/04-agent-loop.md) | Lesson 4: the agent loop written by hand (diagram), safety rails, a trace, and a comparison with RubyLLM. |
| [lessons/05-mcp-server.md](lessons/05-mcp-server.md) | Lesson 5: the same tools served over MCP, how a request travels, the token check, and Claude's test results. |
| [lessons/05-claude-test-questions.md](lessons/05-claude-test-questions.md) | Lesson 5: 16 questions for the Claude connector, the answers the data supports, and what they exposed. |
| [lessons/06-rag-policies.md](lessons/06-rag-policies.md) | Lesson 6: policy search by meaning (chunks, embeddings, pgvector), and why search alone does not stop invented answers. |
| [lessons/07-routing.md](lessons/07-routing.md) | Lesson 7: a router that says what a message needs, code that fetches the policy, and why Ruby decides what is late. |

## Conventions

- **One page per lesson** in `lessons/`, named `NN-short-topic.md`. Each has the same parts:
  status, what was built, decisions and why, what broke, and proof.
- **Facts only.** Numbers in these pages come from a real run. If something has not been run yet,
  the page says "expected".
- **The code is the source of truth.** If a page and the code disagree, fix the page.
- **One colour rule for every diagram.** Slate for everything by default, teal for the one part the
  diagram explains, amber only for "a human approves". So the same colour means the same thing in
  every picture, and each picture has one place to look. Every diagram also gets a text version
  underneath, in a `<details>` block.
- **One running example.** Planted order 2 (the lost package) is the case the README, the plan and
  the diagrams follow. Recorded runs keep the order they really used.
