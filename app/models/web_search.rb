# Whether a model's provider offers hosted web search. RubyLLM has no public check, so this asks
# the protocol a request would use, through private API; anything unexpected answers false.
module WebSearch
  def self.supported?(model)
    return false if model.nil? || model.metadata.to_h.with_indifferent_access[:endpoint]

    provider = provider_for(model.provider.to_s)
    protocol = provider.send(:resolve_protocol, nil, model, tools: {}, schema: nil, thinking: nil, tool_prefs: nil, citations: false)
    aliases = protocol.new(provider, model).send(:server_tool_aliases)
    aliases.respond_to?(:key?) ? aliases.key?(:web_search) : Array(aliases).include?(:web_search)
  rescue StandardError
    false
  end

  # A placeholder key is enough: the provider is never sent a request.
  def self.provider_for(slug)
    (@providers ||= {})[slug] ||= begin
      config = RubyLLM.context { |c| c.public_send(:"#{slug}_api_key=", "capability-check") if c.respond_to?(:"#{slug}_api_key=") }.config
      RubyLLM::Provider.providers.fetch(slug.to_sym).new(config)
    end
  end
  private_class_method :provider_for
end
