require_relative "boot"

require "rails/all"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module RailsAgentStarter
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.1

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets tasks])

    # Open sign-ups: on by default except in production. Set ALLOW_SIGNUPS=true
    # to open a production app, or create users with `bin/rails runner`.
    config.x.allow_signups = ENV.fetch("ALLOW_SIGNUPS") { Rails.env.production? ? "false" : "true" } == "true"

    # Look for Ollama and LM Studio on this machine when nobody has a model yet.
    config.x.detect_local_models = !Rails.env.test?

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"
    # config.eager_load_paths << Rails.root.join("extras")
  end
end
