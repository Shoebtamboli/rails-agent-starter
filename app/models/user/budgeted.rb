module User::Budgeted
  extend ActiveSupport::Concern

  class_methods do
    # monthly_spend for many users in one query, by user id.
    def monthly_spending(users)
      own_key = ProviderKey.where("provider_keys.user_id = ruby_llm_usages.owner_id AND provider_keys.provider = ruby_llm_usages.provider")
      RubyLLM::ActiveRecord::Usage.where(owner: users, created_at: Time.current.all_month).where.not(own_key.arel.exists).group(:owner_id).sum(:total_cost)
    end
  end

  def monthly_budget
    budget_override || Rails.configuration.x.llm[:monthly_budget]&.to_d
  end

  # This month's cost on server-wide keys: providers the user has their own key for are left out.
  def monthly_spend
    ruby_llm_usages.where(created_at: Time.current.all_month).where.not(provider: provider_keys.select(:provider)).sum(:total_cost)
  end

  def budget_reached?
    monthly_budget.present? && monthly_spend >= monthly_budget
  end

  def budget_used_percent
    monthly_budget.positive? ? [ monthly_spend / monthly_budget * 100, 100 ].min.round(1) : 100
  end

  def budget_resets_on
    Date.current.next_month.beginning_of_month
  end
end
