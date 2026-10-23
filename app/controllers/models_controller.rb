class ModelsController < ApplicationController
  layout "settings"

  def index
    @provider_keys = Current.user.provider_keys.order(:provider)
    @server_providers = RubyLLM::Provider.configured_providers(RubyLLM.config).map { |provider| provider.slug.to_s }
    @endpoints = LlmEndpoint.all
  end

  def sync
    results = LlmEndpoint.sync_all.map do |endpoint, count|
      "#{endpoint.name}: #{count ? helpers.pluralize(count, 'model') : 'not running'}"
    end
    redirect_back_or_to models_path, notice: "Checked your servers — #{results.join(' · ')}."
  end
end
