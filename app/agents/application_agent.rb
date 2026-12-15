# Agents in app/agents appear on the Agents page (/agents) on their own: describe one with the
# class attributes below, and override result_for if its reply needs more than parsing.
class ApplicationAgent < RubyLLM::Agent
  chat_class Chat

  # What the Agents page shows. (Not description or call: RubyLLM::Agent uses those names.)
  class_attribute :summary, :input_label, :example_input, :setup_hint, instance_accessor: false
  self.input_label = "Input"

  # Every agent class in app/agents but this one, by file name.
  def self.all
    Rails.root.glob("app/agents/*_agent.rb").sort.filter_map do |path|
      klass = File.basename(path, ".rb").camelize.constantize
      klass unless klass == ApplicationAgent
    end
  end

  def self.find_by_slug(slug)
    all.find { |agent| agent.slug == slug }
  end

  # clinical_notes for ClinicalNotesAgent, used in its URL.
  def self.slug
    name.underscore.delete_suffix("_agent")
  end

  def self.title
    slug.humanize
  end

  # Runs the agent on +input+: the parsed reply when it has a schema, otherwise the text.
  def self.result_for(input)
    reply = new.ask(input)
    reply.parsed || reply.content
  end

  # Why the agent can't run here, or nil when it can: its model must be known, have a key or a
  # server, still be listed, and a model on your own server needs that server answering.
  def self.unavailable_reason
    model = new.chat.model
    endpoint = LlmEndpoint.find(model.metadata.to_h.with_indifferent_access[:endpoint])
    if model.respond_to?(:unlisted?) && model.unlisted?
      "#{model.id} is no longer listed by its server. Is it still running?"
    elsif endpoint && !endpoint.reachable?
      "Its server, #{endpoint.name} at #{endpoint.api_base}, isn't answering. Is it running?"
    end
  rescue RubyLLM::ModelNotFoundError
    "Its model isn't installed or registered here."
  rescue RubyLLM::ConfigurationError => error
    "Its model's provider isn't set up: #{error.message.lines.first.strip}"
  end

  def self.model_id
    new.chat.model.id
  rescue RubyLLM::Error, RubyLLM::ModelNotFoundError, RubyLLM::ConfigurationError
    nil
  end
end
