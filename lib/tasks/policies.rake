namespace :policies do
  desc "Rebuild the policy search index from policies/*_policy.md"
  task index: :environment do
    chunks = Dir[Rails.root.join("policies/*_policy.md")].sort.flat_map { |path| PolicyChunker.call(path) }
    vectors = TextEmbedder.call(chunks.map { |chunk| chunk[:content] })

    PolicyChunk.transaction do
      PolicyChunk.delete_all
      chunks.zip(vectors).each { |chunk, vector| PolicyChunk.create!(**chunk, embedding: vector) }
    end

    puts "policy chunks: #{PolicyChunk.count}"
  end
end
