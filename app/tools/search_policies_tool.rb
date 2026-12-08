class SearchPoliciesTool < RubyLLM::Tool
  description "Searches the store's policies on returns, shipping, refunds and membership. Returns the three " \
              "closest sections with their source, heading and text. Use it before telling a customer what is " \
              "or is not allowed. The closest sections are always returned, even when none answers the question."

  parameter :question, type: :string,
                       description: "The policy question in plain words, for example: can opened perfume be returned?"

  def execute(question:)
    SearchPolicies.call(question)
  end
end
