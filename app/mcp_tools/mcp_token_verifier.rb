# Checks the shared token that Claude sends as "Authorization: Bearer <token>" (claude.ai: Sign-in method
# "API key"). The mcp gem reads the header and calls #verify; this class only decides if the token is right.
# A stand-in until OAuth 2.1 arrives with real users in lesson 9.
class McpTokenVerifier < MCP::Server::OAuth::TokenVerifier
  def initialize(expected_token)
    @expected_token = expected_token
  end

  # secure_compare takes the same time however many characters match, so timing cannot leak the token.
  def verify(token)
    raise MCP::Server::OAuth::InvalidTokenError unless ActiveSupport::SecurityUtils.secure_compare(token, @expected_token)

    MCP::Server::OAuth::AccessToken.new(token: token, client_id: "shared-token")
  end
end
