class EndpointSyncsController < ApplicationController
  # Each check calls every configured server.
  rate_limit to: 10, within: 1.minute, by: -> { Current.user.id },
    with: -> { redirect_back_or_to models_path, alert: "Try again in a minute." }

  def create
    results = LlmEndpoint.sync_all.map do |endpoint, count|
      "#{endpoint.name}: #{count ? helpers.pluralize(count, 'model') : 'not running'}"
    end
    redirect_back_or_to models_path, notice: "Checked your servers — #{results.join(' · ')}."
  end
end
