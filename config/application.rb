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

    # New accounts confirm their email before they can sign in. Off outside production, where no email is sent.
    config.x.verify_emails = ENV.fetch("VERIFY_EMAILS") { Rails.env.production?.to_s } == "true"
    config.x.detect_local_models = !Rails.env.test?
    config.x.allow_private_connectors = ENV.fetch("ALLOW_PRIVATE_CONNECTORS") { Rails.env.production? ? "false" : "true" } == "true"

    # Development has no Solid Queue, so `rails server` checks for due scheduled tasks itself.
    server do
      if Rails.env.development?
        Thread.new do
          loop do
            sleep 60 - Time.now.sec
            Rails.application.reloader.wrap { ScheduledTask.run_due }
          rescue StandardError => error
            Rails.logger.error("Scheduled tasks: #{error.message}")
          end
        end
      end
    end
  end
end
