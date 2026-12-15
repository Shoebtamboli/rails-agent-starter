module ApplicationHelper
  def compact_tokens(count)
    number_to_human(count, units: { unit: "", thousand: "k", million: "M", billion: "B" }, format: "%n%u", precision: 3)
  end

  def usage_cost(cost)
    return "—" if cost.nil?

    number_to_currency(cost, precision: cost.positive? && cost < 0.01 ? 4 : 2)
  end

  def settings_tabs
    { "Account" => [ account_path, "accounts" ], "Preferences" => [ preferences_path, "preferences" ], "Memory" => [ memories_path, "memories" ], "Usage" => [ usage_path, "usages" ], "Connectors" => [ connectors_path, "connectors" ],
      "Skills" => [ skills_path, "skills" ], "Models" => [ models_path, "models" ] }.map do |label, (path, controller)|
      [ label, path, controller_path.split("/").first == controller ]
    end
  end

  def provider_options
    Rails.configuration.x.llm_providers.invert
  end
end
