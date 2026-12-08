require "rails_helper"

RSpec.describe SearchPoliciesMcpTool do
  it "is called search_policies, the same name the agent uses" do
    expect(described_class.tool_name).to eq("search_policies")
  end

  it "requires a question" do
    schema = described_class.input_schema_value.to_h

    expect(schema[:required]).to eq([ "question" ])
    expect(schema[:properties][:question][:type]).to eq("string")
  end

  it "is marked read-only" do
    expect(described_class.annotations_value.to_h).to include(readOnlyHint: true, destructiveHint: false)
  end

  it "returns what SearchPolicies returns, as JSON text" do
    result = { sections: [ { source: "gift_policy", heading: "Gift cards", content: "Gift cards never expire." } ] }
    allow(SearchPolicies).to receive(:call).with("Do gift cards expire?").and_return(result)

    response = described_class.call(question: "Do gift cards expire?").to_h

    expect(response[:content]).to eq([ { type: "text", text: result.to_json } ])
    expect(response[:isError]).to be(false)
  end
end
