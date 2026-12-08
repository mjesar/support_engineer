require "rails_helper"

RSpec.describe PolicyChunker do
  describe ".call" do
    let(:chunks) { described_class.call(file_fixture("gift_policy.md")) }

    it "returns one chunk per section, without the file title" do
      expect(chunks.map { |chunk| chunk[:heading] }).to eq([ "Gift cards", "Gift wrap" ])
    end

    it "keeps the source and puts the title and heading in the content" do
      expect(chunks.first).to eq(
        source: "gift_policy",
        heading: "Gift cards",
        content: "Gift policy: Gift cards\n\nGift cards never expire."
      )
    end
  end
end
