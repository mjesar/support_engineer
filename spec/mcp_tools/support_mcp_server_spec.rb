require "rails_helper"

RSpec.describe SupportMcpServer do
  # dotenv loads .env in tests too, so every example sets its own token and tunnel host.
  def with_env(vars)
    stub_const("ENV", ENV.to_h.except("MCP_AUTH_TOKEN", "PUBLIC_HOST").merge(vars))
  end

  def post_tools_list(headers = {})
    Rack::MockRequest.new(described_class.rack_app).post(
      "/",
      {
        "CONTENT_TYPE" => "application/json",
        "HTTP_ACCEPT" => "application/json, text/event-stream",
        "HTTP_HOST" => "localhost",
        input: { jsonrpc: "2.0", id: 1, method: "tools/list" }.to_json
      }.merge(headers)
    )
  end

  it "lists exactly the four read tools" do
    with_env({})

    tools = JSON.parse(post_tools_list.body).dig("result", "tools")

    expect(tools.map { _1["name"] }).to eq(%w[get_order get_customer get_shipment search_orders search_policies])
  end

  context "with a token set" do
    before { with_env("MCP_AUTH_TOKEN" => "s3cret") }

    it "rejects a request without the token" do
      expect(post_tools_list.status).to eq(401)
    end

    it "rejects a wrong token" do
      expect(post_tools_list("HTTP_AUTHORIZATION" => "Bearer wrong").status).to eq(401)
    end

    it "rejects the token without the Bearer prefix" do
      expect(post_tools_list("HTTP_AUTHORIZATION" => "s3cret").status).to eq(401)
    end

    it "answers with the right bearer token" do
      expect(post_tools_list("HTTP_AUTHORIZATION" => "Bearer s3cret").status).to eq(200)
    end
  end

  context "with a tunnel host set" do
    it "refuses to build without a token, so it never runs open on the internet" do
      with_env("PUBLIC_HOST" => "tunnel.ngrok-free.app")

      expect { described_class.rack_app }.to raise_error(/MCP_AUTH_TOKEN must be set/)
    end

    it "accepts requests for the tunnel host and rejects other hosts" do
      with_env("PUBLIC_HOST" => "tunnel.ngrok-free.app", "MCP_AUTH_TOKEN" => "s3cret")
      auth = { "HTTP_AUTHORIZATION" => "Bearer s3cret" }

      expect(post_tools_list(auth.merge("HTTP_HOST" => "tunnel.ngrok-free.app")).status).to eq(200)
      expect(post_tools_list(auth.merge("HTTP_HOST" => "other.ngrok-free.app")).status).to eq(403)
    end
  end

  it "stays open without a token or a tunnel, for curl and Inspector on localhost" do
    with_env({})

    expect(post_tools_list.status).to eq(200)
  end
end
