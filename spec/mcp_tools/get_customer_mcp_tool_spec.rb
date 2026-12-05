require "rails_helper"

RSpec.describe GetCustomerMcpTool do
  it "is called get_customer, the same name the agent uses" do
    expect(described_class.tool_name).to eq("get_customer")
  end

  it "requires an integer customer id" do
    schema = described_class.input_schema_value.to_h

    expect(schema[:required]).to eq([ "customer_id" ])
    expect(schema[:properties][:customer_id][:type]).to eq("integer")
  end

  it "is marked read-only" do
    expect(described_class.annotations_value.to_h).to include(readOnlyHint: true, destructiveHint: false)
  end

  it "returns what GetCustomer returns, as JSON text" do
    customer = create(:customer)

    response = described_class.call(customer_id: customer.id).to_h

    expect(response[:content]).to eq([ { type: "text", text: GetCustomer.call(customer.id).to_json } ])
    expect(response[:isError]).to be(false)
  end

  it "marks a missing customer as an error" do
    response = described_class.call(customer_id: 0).to_h

    expect(response[:isError]).to be(true)
    expect(response[:content].first[:text]).to include("Customer 0 not found")
  end
end
