require "rails_helper"

RSpec.describe SearchOrdersMcpTool do
  let(:customer) { create(:customer) }

  it "is called search_orders, the same name the agent uses" do
    expect(described_class.tool_name).to eq("search_orders")
  end

  it "requires an integer customer id and leaves the status optional" do
    schema = described_class.input_schema_value.to_h

    expect(schema[:required]).to eq([ "customer_id" ])
    expect(schema[:properties][:customer_id][:type]).to eq("integer")
    expect(schema[:properties][:status][:type]).to eq("string")
  end

  it "is marked read-only" do
    expect(described_class.annotations_value.to_h).to include(readOnlyHint: true, destructiveHint: false)
  end

  it "returns what SearchOrders returns, as JSON text" do
    create(:order, customer: customer)

    response = described_class.call(customer_id: customer.id).to_h

    expect(response[:content]).to eq([ { type: "text", text: SearchOrders.call(customer_id: customer.id).to_json } ])
    expect(response[:isError]).to be(false)
  end

  it "passes the status filter through" do
    create(:order, customer: customer, status: "delivered")
    canceled = create(:order, customer: customer, status: "canceled")

    response = described_class.call(customer_id: customer.id, status: "canceled").to_h
    result = JSON.parse(response[:content].first[:text])

    expect(result["total"]).to eq(1)
    expect(result["orders"].map { _1["id"] }).to eq([ canceled.id ])
  end

  it "marks a missing customer as an error" do
    response = described_class.call(customer_id: 0).to_h

    expect(response[:isError]).to be(true)
    expect(response[:content].first[:text]).to include("Customer 0 not found")
  end
end
