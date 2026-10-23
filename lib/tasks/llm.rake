namespace :llm do
  desc "Register models from config/llm.yml endpoints and local Ollama / LM Studio"
  task sync_endpoints: :environment do
    Rails.application.eager_load! # loads RubyLLM::ActiveRecord through acts_as_chat

    LlmEndpoint.sync_all.each do |endpoint, count|
      puts "#{endpoint.name} (#{endpoint.api_base}): #{count ? "#{count} models" : "not reachable"}"
    end
  end
end
