require "rails_helper"

RSpec.describe SearchPoliciesTool do
  it "is called search_policies by the model" do
    expect(described_class.new.name).to eq("search_policies")
  end

  it "requires a question" do
    schema = described_class.new.parameters_schema

    expect(schema["required"]).to eq([ "question" ])
    expect(schema["properties"]["question"]["type"]).to eq("string")
  end

  it "returns what SearchPolicies returns" do
    result = { sections: [ { source: "gift_policy", heading: "Gift cards", content: "Gift cards never expire." } ] }
    allow(SearchPolicies).to receive(:call).with("Do gift cards expire?").and_return(result)

    expect(described_class.new.call(question: "Do gift cards expire?")).to eq(result)
  end
end
