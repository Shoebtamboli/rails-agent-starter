class User < ApplicationRecord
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

  def monthly_budget
    Rails.application.config_for(:llm)[:monthly_budget]&.to_d
  end

  # This month's cost on server-wide keys: providers the user has their own key for are left out.
  def monthly_spend
    ruby_llm_usages.where(created_at: Time.current.all_month).where.not(provider: provider_keys.select(:provider)).sum(:total_cost)
  end

  private

  def add_starter_connectors
    Array(Rails.application.config_for(:starter)[:connectors]).each { |attributes| connectors.create(attributes) }
  end
end
