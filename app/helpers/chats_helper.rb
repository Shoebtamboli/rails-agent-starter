module ChatsHelper
  def grouped_model_options(selected)
    allowed = Array(Rails.configuration.x.llm[:models])
    endpoints = LlmEndpoint.all.map(&:name)
    providers = RubyLLM::Provider.configured_providers(RubyLLM.config).map { |provider| provider.slug.to_s } |
                (Current.user ? Current.user.provider_keys.pluck(:provider) : [])

    groups = RubyLLM.models.chat_models.all.each_with_object(Hash.new { |hash, key| hash[key] = [] }) do |model, grouped|
      value = "#{model.provider}:#{model.id}"
      endpoint = model.metadata.to_h.with_indifferent_access[:endpoint]

      if endpoint
        grouped[endpoint] << [ model.id, value, { data: { web_search: false, thinking: false } } ] if endpoints.include?(endpoint)
      elsif allowed.any? ? allowed.include?(value) : providers.include?(model.provider.to_s)
        grouped[model.provider.to_s.titleize] << [ model.name || model.id, value, { data: { web_search: WebSearch.supported?(model), thinking: Chat.thinking_supported?(model) } } ]
      end
    end

    grouped_options_for_select(groups.transform_values { |options| options.sort_by(&:first) }.sort.to_h, selected)
  end

  # The part of +text+ around the first of +words+, with each word marked. Everything is escaped.
  def search_excerpt(text, words)
    pattern = Regexp.union(words.map { |word| /#{Regexp.escape(word)}/i })
    start = [ text.index(pattern).to_i - 60, 0 ].max
    excerpt = "#{"…" if start.positive?}#{text[start, 200].squish}#{"…" if text.size > start + 200}"

    safe_join(excerpt.split(/(#{pattern})/).map { |part| part.match?(/\A#{pattern}\z/) ? tag.mark(part, class: "rounded bg-amber-200 px-0.5 text-inherit dark:bg-amber-700") : part })
  end

  def skill_options
    Skill.all.map { |skill| [ skill.slug, skill.name, skill.description ] }
  end

  # None for visitors. Otherwise the user's enabled connectors, then Google Drive once they've connected a Google account.
  def connector_options(user)
    return [] unless user

    options = user.connectors.enabled.order(:name).map { |connector| [ connector.id.to_s, connector.name, connector.url ] }
    user.google_account ? options + [ [ Chat::GOOGLE_DRIVE, "Google Drive", user.google_account.email ] ] : options
  end

  def selected_connectors(chat)
    chat.connector_ids.map(&:to_s) + (chat.google_drive? ? [ Chat::GOOGLE_DRIVE ] : [])
  end

  def tools_switched_off_notice(chat)
    names = chat.tools_switched_off
    "#{names.to_sentence} #{names.many? ? "are" : "is"} off in this chat. Pick a model that supports tools to use #{names.many? ? "them" : "it"}."
  end

  def context_percent(chat)
    (chat.context_fill.to_f * 100).clamp(0, 100).round(1)
  end

  def context_usage_label(chat)
    window, limit = chat.context_window, chat.summarize_at

    label =
      if chat.new_record? then "Context: empty. The ring fills as the chat uses the model's context window."
      elsif window then "Context: #{compact_tokens(chat.context_tokens.to_i)} of #{compact_tokens(window)} tokens (#{context_percent(chat).round}%)."
      else "Context: #{compact_tokens(chat.context_tokens.to_i)} tokens. This model's window size is unknown."
      end

    window && limit ? "#{label} Older messages are summarized at #{(limit * 100).round}%." : label
  end
end
