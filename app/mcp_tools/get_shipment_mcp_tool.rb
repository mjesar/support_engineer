class GetShipmentMcpTool < MCP::Tool
  tool_name "get_shipment"
  description "Looks up where the package of an order is. Takes the order id, not a shipment id. " \
              "Returns the shipment status, carrier, tracking number, last known location and last scan time. " \
              "Returns an error if the order has not shipped yet."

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
    result = GetShipment.call(order_id)

    MCP::Tool::Response.new([ { type: "text", text: result.to_json } ], error: result.key?(:error))
  end
end
