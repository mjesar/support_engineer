class GetOrderMcpTool < MCP::Tool
  tool_name "get_order"
  description "Looks up one order by its id. Returns its status, purchase, shipping and delivery dates, " \
              "and the items with name, category, price and whether they are final sale."

  annotations(
    read_only_hint: true,
    destructive_hint: false,
    idempotent_hint: true,
    open_world_hint: false
  )

  input_schema(
    properties: {
      order_id: { type: "integer", description: "The order id the customer gives, for example 1042" }
    },
    required: [ "order_id" ]
  )

  def self.call(order_id:, server_context: nil)
    result = GetOrder.call(order_id)

    MCP::Tool::Response.new([ { type: "text", text: result.to_json } ], error: result.key?(:error))
  end
end
