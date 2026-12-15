# Decides what a customer message needs before SupportAgent answers it. It only classifies.
# Use a new Router for each message, so an earlier one cannot influence the decision.
class Router < RubyLLM::Agent
  model "openai/gpt-oss-120b", provider: :openai, assume_model_exists: true

  # No tools here: Groq rejects a request that has both a schema and tools.
  schema Route
end
