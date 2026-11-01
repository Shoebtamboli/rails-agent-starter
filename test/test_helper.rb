ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"
require_relative "test_helpers/session_test_helper"

# Building a chat needs a configured provider. Tests never send requests.
RubyLLM.configure { |config| config.openai_api_key ||= "test-key" }

require "turbo/broadcastable/test_helper"
require_relative "support/current_time"

module ActiveSupport
  class TestCase
    include Turbo::Broadcastable::TestHelper

    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    Skill.root = Rails.root.join("test/fixtures/skills")

    # RubyLLM keeps the model registry in memory; start each test from the database.
    setup { RubyLLM.models.load_from_store }

    # Add more helper methods to be used by all tests here...
  end
end
