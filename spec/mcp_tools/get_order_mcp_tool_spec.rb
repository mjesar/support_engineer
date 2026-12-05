require "rails_helper"

RSpec.describe GetOrderMcpTool do
  it "is called get_order, the same name the agent uses" do
    expect(described_class.tool_name).to eq("get_order")
  end

  it "requires an integer order id" do
    schema = described_class.input_schema_value.to_h

    expect(schema[:required]).to eq([ "order_id" ])
    expect(schema[:properties][:order_id][:type]).to eq("integer")
  end

  it "is marked read-only" do
    expect(described_class.annotations_value.to_h).to include(readOnlyHint: true, destructiveHint: false)
  end

  it "returns what GetOrder returns, as JSON text" do
    order = create(:order)

    response = described_class.call(order_id: order.id).to_h

    expect(response[:content]).to eq([ { type: "text", text: GetOrder.call(order.id).to_json } ])
    expect(response[:isError]).to be(false)
  end

  it "marks a missing order as an error" do
    response = described_class.call(order_id: 0).to_h

    expect(response[:isError]).to be(true)
    expect(response[:content].first[:text]).to include("Order 0 not found")
  end
end
