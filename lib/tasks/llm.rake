namespace :llm do
  desc "Register the models served by the endpoints in config/llm.yml"
  task sync_endpoints: :environment do
    Rails.application.eager_load! # loads RubyLLM::ActiveRecord through acts_as_chat

    LlmEndpoint.all.each do |endpoint|
      puts "#{endpoint.name}: #{endpoint.sync!.join(', ')}"
    rescue => e
      warn "#{endpoint.name}: #{e.message}"
    end
  end
end
