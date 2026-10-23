class ModelsController < ApplicationController
  layout "settings"

  def index
    @endpoints = LlmEndpoint.all
    @providers = RubyLLM::Provider.configured_providers(RubyLLM.config).map(&:slug)
  end

  def sync
    counts = LlmEndpoint.all.map { |endpoint| "#{endpoint.name}: #{endpoint.sync!.size}" }
    redirect_to models_path, notice: counts.any? ? "Synced #{counts.join(', ')}." : "No endpoints in config/llm.yml."
  rescue => error
    redirect_to models_path, alert: error.message
  end
end
