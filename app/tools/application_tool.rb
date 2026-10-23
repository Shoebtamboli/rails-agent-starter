# Tools marked read_only stay available in plan mode.
class ApplicationTool < RubyLLM::Tool
  def self.read_only
    @read_only = true
  end

  def self.read_only?
    @read_only || false
  end
end
