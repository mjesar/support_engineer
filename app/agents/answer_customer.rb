# Answers one customer message: the router decides if the store's policies are needed, and this
# class fetches them, so the agent cannot forget to read them.
class AnswerCustomer
  def self.call(question)
    new(question).call
  end

  def initialize(question)
    @question = question
  end

  def call
    agent = SupportAgent.new
    # append: true keeps the agent's own prompt; without it this text would replace it.
    agent.with_instructions(policy_instructions, append: true) if needs_policy?
    agent.ask(@question)
  end

  private

  def needs_policy?
    Router.new.ask(@question).parsed["needs_policy"]
  end

  def policy_instructions
    "Store policy sections for this message:\n#{SearchPolicies.call(@question).to_json}"
  end
end
