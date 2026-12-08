# Policies and questions must use the same model, or their vectors cannot be compared.
class TextEmbedder
  MODEL = "nomic-embed-text"

  def self.call(text)
    RubyLLM.embed(text, model: MODEL, provider: :ollama, assume_model_exists: true).vectors
  end
end
