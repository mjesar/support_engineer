require "rails_helper"

# One request through the real Rails stack, to prove /mcp is mounted. The token and host rules
# are covered in spec/mcp_tools/support_mcp_server_spec.rb.
RSpec.describe "POST /mcp", type: :request do
  # The route builds the transport when routes load, so reload them with a known token,
  # and again afterwards (once the stub is gone) with the real environment.
  around do |example|
    example.run
    Rails.application.reload_routes!
  end

  before do
    stub_const("ENV", ENV.to_h.except("PUBLIC_HOST").merge("MCP_AUTH_TOKEN" => "s3cret"))
    Rails.application.reload_routes!
    host! "localhost"
  end

  def post_mcp(body, headers = {})
    post "/mcp", params: body.to_json,
                 headers: { "Content-Type" => "application/json", "Accept" => "application/json, text/event-stream" }.merge(headers)
  end

  it "rejects a request without the bearer token" do
    post_mcp({ jsonrpc: "2.0", id: 1, method: "tools/list" })

    expect(response).to have_http_status(:unauthorized)
  end

  it "runs a tool call with the bearer token" do
    customer = create(:customer, name: "Ana Silva")

    post_mcp({ jsonrpc: "2.0", id: 1, method: "tools/call", params: { name: "get_customer", arguments: { customer_id: customer.id } } },
             "Authorization" => "Bearer s3cret")

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.dig("result", "content", 0, "text")).to include("Ana Silva")
  end
end
