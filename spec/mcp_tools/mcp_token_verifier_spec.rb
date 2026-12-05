require "rails_helper"

RSpec.describe McpTokenVerifier do
  subject(:verifier) { described_class.new("s3cret") }

  it "accepts the expected token" do
    expect(verifier.verify("s3cret")).to be_a(MCP::Server::OAuth::AccessToken)
  end

  it "rejects any other token" do
    expect { verifier.verify("wrong") }.to raise_error(MCP::Server::OAuth::InvalidTokenError)
  end

  it "rejects a token that only starts with the right characters" do
    expect { verifier.verify("s3cret-and-more") }.to raise_error(MCP::Server::OAuth::InvalidTokenError)
  end
end
