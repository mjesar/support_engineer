require "rails_helper"

# The router and the agent are faked: this spec checks the code between them, not the model.
RSpec.describe AnswerCustomer do
  let(:question) { "My parcel never came." }
  let(:reply) { instance_double(RubyLLM::Message) }
  let(:agent) { instance_double(SupportAgent, ask: reply, with_instructions: nil) }

  before do
    allow(SupportAgent).to receive(:new).and_return(agent)
    allow(SearchPolicies).to receive(:call).and_return(sections: [ { heading: "Lost packages" } ])
  end

  def route_with(needs_policy:)
    route = instance_double(RubyLLM::Message, parsed: { "needs_policy" => needs_policy })
    allow(Router).to receive(:new).and_return(instance_double(Router, ask: route))
  end

  it "gives the agent the policy sections before asking it, when the router says they are needed" do
    route_with(needs_policy: true)

    expect(described_class.call(question)).to eq(reply)
    expect(agent).to have_received(:with_instructions).with(/Lost packages/, append: true).ordered
    expect(agent).to have_received(:ask).with(question).ordered
    expect(SearchPolicies).to have_received(:call).with(question)
  end

  it "asks the agent without searching the policies when they are not needed" do
    route_with(needs_policy: false)

    expect(described_class.call(question)).to eq(reply)
    expect(SearchPolicies).not_to have_received(:call)
    expect(agent).not_to have_received(:with_instructions)
  end
end
