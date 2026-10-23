module ApplicationHelper
  # A chat's title, or its opening message until it has one.
  def chat_title(chat)
    return chat.title if chat.title.present?

    opener = chat.messages.find { |message| message.role.to_s == "user" }
    opener&.content.presence&.truncate(40) || "New chat"
  end

  def compact_tokens(count)
    number_to_human(count, units: { unit: "", thousand: "k", million: "M", billion: "B" }, format: "%n%u", precision: 3)
  end

  # Unknown prices (e.g. your own endpoints) show as a dash, not $0.
  def usage_cost(cost)
    return "—" if cost.nil?

    number_to_currency(cost, precision: cost.positive? && cost < 0.01 ? 4 : 2)
  end

  # Models for the picker, grouped by provider or endpoint. See config/llm.yml.
  def grouped_model_options(selected)
    allowed = Array(Rails.application.config_for(:llm)[:models])
    endpoints = LlmEndpoint.all.map(&:name)
    providers = RubyLLM::Provider.configured_providers(RubyLLM.config).map { |provider| provider.slug.to_s } |
                Current.user.provider_keys.pluck(:provider)

    groups = RubyLLM.models.chat_models.all.each_with_object(Hash.new { |hash, key| hash[key] = [] }) do |model, grouped|
      value = "#{model.provider}:#{model.id}"
      endpoint = model.metadata.to_h.with_indifferent_access[:endpoint]

      if endpoint
        grouped[endpoint] << [ model.id, value, { data: { web_search: false } } ] if endpoints.include?(endpoint)
      elsif allowed.any? ? allowed.include?(value) : providers.include?(model.provider.to_s)
        grouped[model.provider.to_s.titleize] << [ model.name || model.id, value, { data: { web_search: WebSearch.supported?(model) } } ]
      end
    end

    grouped_options_for_select(groups.transform_values { |options| options.sort_by(&:first) }.sort.to_h, selected)
  end
end
