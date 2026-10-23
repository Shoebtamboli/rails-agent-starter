class ModelsController < ApplicationController
  layout "settings"

  def index
    @provider_keys = Current.user.provider_keys.order(:provider)
    @server_providers = RubyLLM::Provider.configured_providers(RubyLLM.config).map { |provider| provider.slug.to_s }
    @endpoints = LlmEndpoint.all
  end
end
