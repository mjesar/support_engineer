class SearchPoliciesMcpTool < MCP::Tool
  tool_name "search_policies"
  description "Searches the store's policies on returns, shipping, refunds and membership. Returns the three " \
              "closest sections with their source, heading and text. Use it before telling a customer what is " \
              "or is not allowed. The closest sections are always returned, even when none answers the question."

  annotations(
    read_only_hint: true,
    destructive_hint: false,
    idempotent_hint: true,
    open_world_hint: false
  )

  input_schema(
    properties: {
      question: {
        type: "string",
        description: "The policy question in plain words, for example: can opened perfume be returned?"
      }
    },
    required: [ "question" ]
  )

  def self.call(question:, server_context: nil)
    result = SearchPolicies.call(question)

    MCP::Tool::Response.new([ { type: "text", text: result.to_json } ], error: result.key?(:error))
  end
end
