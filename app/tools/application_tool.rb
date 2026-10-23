# Base class for this app's tools. Mark tools that only read data with
# `read_only` so they stay available in plan mode.
class ApplicationTool < RubyLLM::Tool
  def self.read_only
    @read_only = true
  end

  def self.read_only?
    @read_only || false
  end
end
