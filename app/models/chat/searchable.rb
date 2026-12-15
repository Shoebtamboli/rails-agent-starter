module Chat::Searchable
  extend ActiveSupport::Concern

  MAX_WORDS = 8

  class_methods do
    # Chats whose title or messages contain every word of +query+, in any order.
    # ponytail: LIKE reads every message of the user's chats, and ignores case only for a-z (SQLite).
    # Move to an FTS5 table, or your database's full-text search, when that gets slow.
    def search(query)
      search_words(query).reduce(all) do |chats, word|
        in_messages = Message.spoken.where(Message.arel_table[:content].matches(like(word), "\\"))
        chats.where(arel_table[:title].matches(like(word), "\\")).or(chats.where(id: in_messages.select(:chat_id)))
      end
    end

    # The first message in each of +chats+ that contains a word of +query+, by chat id.
    def search_matches(chats, query)
      words = search_words(query)
      return {} if words.empty?

      any_word = words.map { |word| Message.arel_table[:content].matches(like(word), "\\") }.reduce(:or)
      first_ids = Message.spoken.where(chat_id: chats.map(&:id)).where(any_word).group(:chat_id).minimum(:id).values
      Message.where(id: first_ids).index_by(&:chat_id)
    end

    def search_words(query)
      query.to_s.split.first(MAX_WORDS)
    end

    private

    def like(word)
      "%#{sanitize_sql_like(word)}%"
    end
  end
end
