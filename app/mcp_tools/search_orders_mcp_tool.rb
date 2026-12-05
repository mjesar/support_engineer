class SearchOrdersMcpTool < MCP::Tool
  tool_name "search_orders"
  description "Lists a customer's most recent orders, newest first, up to 10, with the real total count. " \
              "Each entry has the order id, status and dates. Use it when the customer does not know their " \
              "order id, then call get_order for the details of one order."

  annotations(
    read_only_hint: true,
    destructive_hint: false,
    idempotent_hint: true,
    open_world_hint: false
  )

  input_schema(
    properties: {
      customer_id: { type: "integer", description: "The customer id, for example 68585" },
      status: {
        type: "string",
        description: "Only orders with this status: created, approved, invoiced, processing, " \
                     "shipped, delivered, canceled or unavailable"
      }
    },
    required: [ "customer_id" ]
  )

  def self.call(customer_id:, status: nil, server_context: nil)
    result = SearchOrders.call(customer_id:, status:)

    MCP::Tool::Response.new([ { type: "text", text: result.to_json } ], error: result.key?(:error))
  end
end
