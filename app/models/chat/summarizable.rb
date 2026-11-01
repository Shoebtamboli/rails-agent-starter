module Chat::Summarizable
  extend ActiveSupport::Concern

  SUMMARY_PROMPT = <<~TEXT.squish
    Summarize this conversation so it can continue without the original messages.
    Keep facts, decisions, names, numbers, tool results that matter, open questions
    and the user's preferences. Write concise notes, not a narrative.
  TEXT

  # The last request's prompt (cached parts included) plus its reply: where the next request starts.
  def context_tokens
    last = ruby_llm_usages.where(operation: "chat", status: "succeeded").reorder(id: :desc).first
    last && [ last.input_tokens, last.cache_read_tokens, last.cache_write_tokens, last.output_tokens ].sum(&:to_i)
  end

  def context_window
    registry_model.context_window if model_id
  rescue RubyLLM::ModelNotFoundError
    nil
  end

  def context_fill
    used, window = context_tokens, context_window
    used.to_f / window if used && window.to_i.positive?
  end

  def summarize_at
    Rails.configuration.x.llm[:summarize_at]
  end

  def summarized?
    summarized_through_id.present?
  end

  def context_nearly_full?
    summarize_at.present? && context_fill.to_f >= summarize_at
  end

  def first_unsummarized_message
    messages.where(id: summarized_through_id.next..).order(:id).first if summarized?
  end

  def summarize_if_nearly_full
    older = unsummarized_history if context_nearly_full?

    if older.present?
      summarize(older)
      broadcast_summary_divider
    end
  rescue => error
    Rails.error.report(error) # the reply goes ahead with the full history
  end

  private

  def unsummarized_history
    if (latest_question = messages.from_user.maximum(:id))
      messages.where(id: (summarized_through_id.to_i + 1)...latest_question).order(:id).to_a
    end
  end

  def summarize(older)
    notes = older.filter_map { |message| "#{message.role}: #{message.content.truncate(4_000)}" if message.content.present? }
    notes.unshift("Summary of the conversation before this:\n#{context_summary}") if context_summary.present?

    summary = side_chat.with_instructions(SUMMARY_PROMPT).ask(notes.join("\n\n")).content
    update!(context_summary: summary, summarized_through_id: older.last.id)
  end

  def broadcast_summary_divider
    broadcast_remove_to self, target: "context_divider"
    broadcast_before_to self, target: first_unsummarized_message, partial: "chats/context_divider", locals: { chat: self }
  end

  def summary_instructions
    if context_summary.present?
      "Earlier messages in this conversation were summarized to fit your context window. Summary:\n\n#{context_summary}"
    end
  end

  # Overrides RubyLLM's loader for each request, so summarized messages aren't sent. ChatTest pins it.
  def eager_load_messages
    summarized? ? super.reject { |message| message.id <= summarized_through_id } : super
  end
end
