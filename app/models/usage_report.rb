# Sums RubyLLM's usage ledger (one row per provider request) for display.
#
#   UsageReport.new(user.ruby_llm_usages.where(created_at: 30.days.ago..)).totals
#   # => { requests: 12, input_tokens: 5310, output_tokens: 980, cost: 0.0213 }
#
# cost is nil when no row has a price, e.g. models on your own endpoints.
class UsageReport
  SUMS = {
    requests: "COUNT(*)",
    input_tokens: "COALESCE(SUM(input_tokens), 0)",
    output_tokens: "COALESCE(SUM(output_tokens), 0)",
    cost: "SUM(total_cost)"
  }.freeze

  def initialize(scope)
    @scope = scope
  end

  def totals
    rows(@scope).first
  end

  def by_model
    rows(@scope.group(:provider, :model).order(Arel.sql("COUNT(*) DESC")), :provider, :model)
  end

  # Busiest chats first. chat_id is nil for chats that were deleted.
  def by_chat(limit: 10)
    rows(@scope.group(:chat_id).order(Arel.sql("COALESCE(SUM(input_tokens), 0) + COALESCE(SUM(output_tokens), 0) DESC")).limit(limit), :chat_id)
  end

  private

  def rows(scope, *keys)
    scope.pluck(*keys, *SUMS.values.map { |sql| Arel.sql(sql) }).map do |values|
      (keys + SUMS.keys).zip(Array(values)).to_h
    end
  end
end
