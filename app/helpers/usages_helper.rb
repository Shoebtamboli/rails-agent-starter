module UsagesHelper
  def usage_stat_cards(totals)
    [ [ "Requests", number_with_delimiter(totals[:requests]) ], [ "Input tokens", compact_tokens(totals[:input_tokens]) ],
      [ "Output tokens", compact_tokens(totals[:output_tokens]) ], [ "Cost", usage_cost(totals[:cost]) ] ]
  end

  def usage_rows_by_model(report)
    report.by_model.map { |row| [ row[:model], row[:provider], row ] }
  end

  def usage_rows_by_chat(report, chats)
    report.by_chat.map do |row|
      chat = chats[row[:chat_id]]
      [ chat ? link_to(chat.display_title, chat_path(chat), class: "hover:underline") : "Other (titles, deleted chats)", nil, row ]
    end
  end
end
