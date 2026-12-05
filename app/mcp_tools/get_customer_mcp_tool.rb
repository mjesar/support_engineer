class GetCustomerMcpTool < MCP::Tool
  tool_name "get_customer"
  description "Looks up a customer by id. Returns their name, city and state. " \
              "It does not return contact details or orders; use search_orders to list a customer's orders."

  annotations(
    read_only_hint: true,
    destructive_hint: false,
    idempotent_hint: true,
    open_world_hint: false
  )

  input_schema(
    properties: {
      customer_id: { type: "integer", description: "The customer id, for example 68585" }
    },
    required: [ "customer_id" ]
  )

  def self.call(customer_id:, server_context: nil)
    result = GetCustomer.call(customer_id)

    MCP::Tool::Response.new([ { type: "text", text: result.to_json } ], error: result.key?(:error))
  end
end
