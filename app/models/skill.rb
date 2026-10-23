# A skill is a folder in app/skills with a SKILL.md: YAML frontmatter
# (name, description, optional tools) followed by instructions for the model.
#
#   ---
#   name: Timekeeper
#   description: Answers questions about the current date and time.
#   tools: [current_time]
#   ---
#   Always check the clock with the current_time tool before answering.
#
# Tools are RubyLLM::Tool classes in app/tools, referenced by file name.
class Skill
  ROOT = Rails.root.join("app/skills")

  attr_reader :slug, :name, :description, :instructions, :tool_names

  def self.all
    Dir[ROOT.join("*/SKILL.md")].sort.map { |path| load(path) }
  end

  def self.where(slugs)
    all.select { |skill| Array(slugs).include?(skill.slug) }
  end

  def self.load(path)
    frontmatter, body = File.read(path).match(/\A---\s*\n(.*?)\n---\s*\n(.*)\z/m)&.captures
    raise ArgumentError, "#{path} needs YAML frontmatter between --- lines" unless frontmatter

    meta = YAML.safe_load(frontmatter) || {}
    new(slug: File.basename(File.dirname(path)), name: meta["name"], description: meta["description"],
        tool_names: Array(meta["tools"]), instructions: body.strip)
  end

  def initialize(slug:, name:, description:, tool_names:, instructions:)
    @slug, @name, @description, @tool_names, @instructions = slug, name || slug.titleize, description, tool_names, instructions
  end

  def tools
    tool_names.map { |tool_name| tool_name.to_s.camelize.constantize }
  end
end
