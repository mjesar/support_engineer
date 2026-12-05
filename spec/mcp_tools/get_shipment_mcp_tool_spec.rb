require "rails_helper"

RSpec.describe GetShipmentMcpTool do
  it "is called get_shipment, the same name the agent uses" do
    expect(described_class.tool_name).to eq("get_shipment")
  end

  it "takes an integer order id, not a shipment id" do
    schema = described_class.input_schema_value.to_h

    expect(schema[:required]).to eq([ "order_id" ])
    expect(schema[:properties][:order_id][:type]).to eq("integer")
  end

  it "is marked read-only" do
    expect(described_class.annotations_value.to_h).to include(readOnlyHint: true, destructiveHint: false)
  end

  it "returns what GetShipment returns, as JSON text" do
    shipment = create(:shipment)

    response = described_class.call(order_id: shipment.order_id).to_h

    expect(response[:content]).to eq([ { type: "text", text: GetShipment.call(shipment.order_id).to_json } ])
    expect(response[:isError]).to be(false)
  end

  it "marks an order that has not shipped as an error" do
    order = create(:order)

    response = described_class.call(order_id: order.id).to_h

    expect(response[:isError]).to be(true)
    expect(response[:content].first[:text]).to include("has no shipment")
  end
end
