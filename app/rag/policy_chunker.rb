class PolicyChunker
  def self.call(path)
    new(path).call
  end

  def initialize(path)
    @path = path
  end

  def call
    title, *sections = File.read(@path).split(/^## /)
    sections.map { |section| chunk(title.delete_prefix("# ").strip, section) }
  end

  private

  def chunk(title, section)
    heading, body = section.split("\n", 2)
    { source: File.basename(@path, ".md"), heading: heading, content: "#{title}: #{heading}\n\n#{body.strip}" }
  end
end
