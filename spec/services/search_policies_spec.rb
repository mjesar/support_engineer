require "rails_helper"

RSpec.describe SearchPolicies do
  describe ".call" do
    # Hand-made vectors instead of Ollama, which CI does not have. Each points a little further
    # away from the question than the one before, so the right order is known.
    def vector(angle)
      [ Math.cos(angle), Math.sin(angle) ] + [ 0.0 ] * 766
    end

    def create_chunk(heading, angle)
      PolicyChunk.create!(source: "gift_policy", heading: heading, content: "About #{heading}", embedding: vector(angle))
    end

    before do
      create_chunk("Far", 1.5)
      create_chunk("Closest", 0.1)
      create_chunk("Third", 1.0)
      create_chunk("Second", 0.5)
      allow(TextEmbedder).to receive(:call).with("Do gift cards expire?").and_return(vector(0))
    end

    let(:sections) { described_class.call("Do gift cards expire?")[:sections] }

    it "returns the three closest sections, closest first" do
      expect(sections.map { |section| section[:heading] }).to eq([ "Closest", "Second", "Third" ])
    end

    it "returns only the source, heading and content of a section" do
      expect(sections.first).to eq(source: "gift_policy", heading: "Closest", content: "About Closest")
    end
  end
end
