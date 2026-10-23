class User < ApplicationRecord
  has_secure_password
  has_many :sessions, dependent: :destroy
  has_many :chats, dependent: :destroy
  has_many :connectors, dependent: :destroy
  has_many :provider_keys, dependent: :destroy
  has_many :ruby_llm_usages, as: :owner, class_name: "RubyLLM::ActiveRecord::Usage", dependent: :delete_all

  validates :email_address, presence: true, uniqueness: true
  validates :password, length: { minimum: 10 }, allow_nil: true

  # Starter connectors from config/starter.yml. A bad entry is skipped
  # rather than blocking sign-up.
  after_create do
    Array(Rails.application.config_for(:starter)[:connectors]).each { |attributes| connectors.create(attributes) }
  end

  normalizes :email_address, with: ->(e) { e.strip.downcase }
end
