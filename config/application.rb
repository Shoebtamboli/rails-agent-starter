require_relative "boot"

require "rails/all"

Bundler.require(*Rails.groups)

module RailsAgentStarter
  class Application < Rails::Application
    config.load_defaults 8.1
    config.autoload_lib(ignore: %w[assets tasks])

    config.x.llm = config_for(:llm)
    config.x.starter = config_for(:starter)
    config.x.connector_directory = config_for(:connector_directory)
    config.x.allow_signups = ENV.fetch("ALLOW_SIGNUPS") { Rails.env.production? ? "false" : "true" } == "true"
    config.x.detect_local_models = !Rails.env.test?
    config.x.allow_private_connectors = ENV.fetch("ALLOW_PRIVATE_CONNECTORS") { Rails.env.production? ? "false" : "true" } == "true"
  end
end
