# A folder in app/skills with a SKILL.md: YAML frontmatter (name, description, tools), then instructions.
class Skill
  cattr_accessor :root, default: Rails.root.join("app/skills")

  attr_reader :slug, :name, :description, :instructions, :tool_names

  def self.all
    Dir[root.join("*/SKILL.md")].sort.map { |path| load(path) }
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
