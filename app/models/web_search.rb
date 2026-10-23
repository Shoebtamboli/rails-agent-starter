# Whether a model can use its provider's hosted web search through RubyLLM
# (`chat.with_provider_tools(:web_search)`).
#
# Support belongs to the provider's protocol, not the model catalog, and
# RubyLLM has no public check, so this asks the protocol a request would use.
# Any surprise (a RubyLLM upgrade, an unusual provider) answers false: the
# toggle is hidden rather than a chat breaking.
module WebSearch
  def self.supported?(model)
    return false if model.nil? || model.metadata.to_h.with_indifferent_access[:endpoint] # your own servers have no hosted search

    provider = provider_for(model.provider.to_s)
    protocol = provider.send(:resolve_protocol, nil, model, tools: {}, schema: nil, thinking: nil, tool_prefs: nil, citations: false)
    aliases = protocol.new(provider, model).send(:server_tool_aliases)
    aliases.respond_to?(:key?) ? aliases.key?(:web_search) : Array(aliases).include?(:web_search)
  rescue StandardError
    false
  end

  # A provider built on a placeholder key: it is only asked which protocol it
  # would use, never sent a request, so users with only their own key count too.
  def self.provider_for(slug)
    (@providers ||= {})[slug] ||= begin
      config = RubyLLM.context { |c| c.public_send(:"#{slug}_api_key=", "capability-check") if c.respond_to?(:"#{slug}_api_key=") }.config
      RubyLLM::Provider.providers.fetch(slug.to_sym).new(config)
    end
  end
  private_class_method :provider_for
end
