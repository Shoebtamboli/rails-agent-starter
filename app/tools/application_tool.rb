# Tools marked read_only stay available in plan mode. A class_attribute, so subclasses inherit the mark.
class ApplicationTool < RubyLLM::Tool
  class_attribute :read_only_tool, default: false, instance_accessor: false, instance_predicate: false

  def self.read_only
    self.read_only_tool = true
  end

  def self.read_only?
    read_only_tool
  end
end
