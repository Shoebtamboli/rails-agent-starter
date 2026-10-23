class EndpointSyncsController < ApplicationController
  def create
    results = LlmEndpoint.sync_all.map do |endpoint, count|
      "#{endpoint.name}: #{count ? helpers.pluralize(count, 'model') : 'not running'}"
    end
    redirect_back_or_to models_path, notice: "Checked your servers — #{results.join(' · ')}."
  end
end
