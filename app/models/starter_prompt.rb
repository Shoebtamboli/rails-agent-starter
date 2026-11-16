StarterPrompt = Data.define(:title, :feature, :prompt, :skills, :connector_ids, :mode, :attach, :run_code) do
  def self.for(user)
    skill_slugs = Skill.all.map(&:slug)
    connectors = user.connectors.enabled.pluck(:name, :id).to_h

    Array(Rails.application.config_for(:starter)[:prompts]).filter_map do |entry|
      entry = entry.to_h.symbolize_keys
      skills = Array(entry[:skills]).map(&:to_s)
      connector_names = Array(entry[:connectors]).map(&:to_s)
      run_code = entry[:run_code] == true
      next unless (skills - skill_slugs).empty? && (connector_names - connectors.keys).empty?
      next if run_code && !Chat.code_execution_available?

      new(title: entry[:title], feature: entry[:feature], prompt: entry[:prompt], skills:,
          connector_ids: connectors.values_at(*connector_names), mode: Chat::MODES.key?(entry[:mode].to_s) ? entry[:mode].to_s : "auto",
          attach: entry[:attach] == true, run_code:)
    end
  end
end
