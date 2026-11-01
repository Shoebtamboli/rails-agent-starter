module User::Budgeted
  extend ActiveSupport::Concern

  def monthly_budget
    Rails.configuration.x.llm[:monthly_budget]&.to_d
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
