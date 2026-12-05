class SupportMcpServer
  TOOLS = [ GetOrderMcpTool, GetCustomerMcpTool, GetShipmentMcpTool, SearchOrdersMcpTool ].freeze

  # Stateless with plain JSON replies: every request stands alone, so it works across Puma workers
  # and code reloads, and needs no session store. These read tools need nothing kept between calls.
  def self.rack_app
    MCP::Server::Transports::StreamableHTTPTransport.new(server, stateless: true, enable_json_response: true, allowed_hosts: [ ENV["PUBLIC_HOST"] ].compact)
  end

  def self.server
    MCP::Server.new(name: "support_engineer", tools: TOOLS)
  end
end
