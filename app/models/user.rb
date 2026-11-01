class User < ApplicationRecord
  include Budgeted

  has_secure_password
  has_many :sessions, dependent: :destroy
  has_many :chats, dependent: :destroy
  has_many :connectors, dependent: :destroy
  has_many :provider_keys, dependent: :destroy
  has_many :ruby_llm_usages, as: :owner, class_name: "RubyLLM::ActiveRecord::Usage", dependent: :delete_all

  validates :email_address, presence: true, uniqueness: true
  validates :password, length: { minimum: 10 }, allow_nil: true

  normalizes :email_address, with: ->(e) { e.strip.downcase }

  after_create :add_starter_connectors

  def sessions_besides(session)
    sessions.excluding(session)
  end

  private

  def add_starter_connectors
    Array(Rails.application.config_for(:starter)[:connectors]).each { |attributes| connectors.create(attributes) }
  end
end
