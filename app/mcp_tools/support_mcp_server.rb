class SupportMcpServer
  TOOLS = [ GetOrderMcpTool, GetCustomerMcpTool, GetShipmentMcpTool, SearchOrdersMcpTool, SearchPoliciesMcpTool ].freeze

  # Stateless with plain JSON replies: every request stands alone, so it works across Puma workers
  # and code reloads, and needs no session store. These read tools need nothing kept between calls.
  def self.rack_app
    MCP::Server::Transports::StreamableHTTPTransport.new(
      server,
      stateless: true,
      enable_json_response: true,
      allowed_hosts: [ public_host ].compact,
      token_verifier: token_verifier
    )
  end

  def self.server
    MCP::Server.new(name: "support_engineer", tools: TOOLS)
  end

  # With a tunnel open the server is on the internet, so it must never run without a token.
  # Without a tunnel and without a token it stays open (nil), for curl and Inspector on localhost.
  def self.token_verifier
    token = ENV["MCP_AUTH_TOKEN"].presence
    return McpTokenVerifier.new(token) if token
    raise "MCP_AUTH_TOKEN must be set when PUBLIC_HOST is set. Generate one with: openssl rand -hex 64" if public_host

    nil
  end

  # The tunnel's hostname (ngrok). Without it the transport accepts only localhost.
  def self.public_host
    ENV["PUBLIC_HOST"].presence
  end
end
