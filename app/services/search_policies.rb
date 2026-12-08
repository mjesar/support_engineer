class SearchPolicies
  # Three, because the closest section is not always the one that decides: exceptions often sit in the next one.
  LIMIT = 3

  def self.call(question)
    new(question).call
  end

  def initialize(question)
    @question = question
  end

  def call
    { sections: closest_chunks.map { |chunk| section_details(chunk) } }
  end

  private

  def closest_chunks
    PolicyChunk.nearest_neighbors(:embedding, TextEmbedder.call(@question), distance: "cosine").first(LIMIT)
  end

  def section_details(chunk)
    { source: chunk.source, heading: chunk.heading, content: chunk.content }
  end
end
