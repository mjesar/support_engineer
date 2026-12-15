require "rails_helper"

RSpec.describe Router do
  # The message that failed in lesson 6: the agent looked up the order and skipped the policy.
  it "sees that a lost parcel needs both order data and policy", vcr: { cassette_name: "router/lost_parcel" } do
    route = described_class.new.ask("My parcel never came. It is order 2. What can you do?").parsed

    expect(route).to include("needs_order_data" => true, "needs_policy" => true)
  end
end
