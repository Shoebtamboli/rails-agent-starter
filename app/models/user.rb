class User < ApplicationRecord
  include Budgeted

  has_secure_password
  normalizes :email_address, with: ->(e) { e.strip.downcase }

  # The link in the confirmation email; changing the address voids it.
  generates_token_for(:email_verification, expires_in: 1.day) { email_address }

  has_many :sessions, dependent: :destroy
  has_many :scheduled_tasks, dependent: :destroy
  has_many :chats, dependent: :destroy
  has_many :memories, dependent: :destroy
  has_many :connectors, dependent: :destroy
  has_many :provider_keys, dependent: :destroy
  has_one :google_account, dependent: :destroy
  has_many :ruby_llm_usages, as: :owner, class_name: "RubyLLM::ActiveRecord::Usage", dependent: :delete_all

  validates :email_address, presence: true, uniqueness: true
  validates :password, length: { minimum: 10 }, allow_nil: true

  # Preferences: what a new chat starts with, and instructions sent with every chat.
  normalizes :default_model, :default_mode, :custom_instructions, with: ->(value) { value.strip.presence }
  validates :default_mode, inclusion: { in: Chat::MODES.keys }, allow_nil: true
  validates :custom_instructions, length: { maximum: 2_000 }

  # Set by an admin; blank uses the app's monthly_budget.
  validates :budget_override, numericality: { greater_than_or_equal_to: 0, less_than: 1_000_000 }, allow_nil: true

  # There's no name field, so the greeting uses the email's local part: "jane.doe@..." is "Jane.doe".
  def first_name
    email_address.split("@").first.humanize
  end

  def sessions_besides(session)
    sessions.excluding(session)
  end

  def add_starter_connectors
    Array(Rails.configuration.x.starter[:connectors]).each { |attributes| connectors.create(attributes) }
  end
end
