# Sums RubyLLM's usage ledger. cost is nil when no row has a price, e.g. your own endpoints.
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

  # chat_id is nil for deleted chats.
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
