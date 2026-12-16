class ChatsController < ApplicationController
  include ComposerParams

  # Visitors can look at the new-chat page; sending opens the sign-in modal, and create needs an account.
  allow_unauthenticated_access only: :new
  before_action :set_chat, only: %i[show update destroy]
  rate_limit to: Rails.configuration.x.llm[:messages_per_minute], within: 1.minute, by: -> { Current.user.id }, only: :create,
    with: -> { redirect_back_or_to root_path, alert: "You're sending messages too quickly. Wait a minute and try again." }

  def index
    @query = params[:q].to_s.strip
    @chats = Current.user.chats.search(@query).order(created_at: :desc).with_opener_content
    @matches = Chat.search_matches(@chats, @query)
    @message_counts = Message.where(chat: Current.user.chats).group(:chat_id).count
  end

  def new
    @chat = Chat.new(user: Current.user, mode: Current.user&.default_mode || "auto")
    @model_options = helpers.grouped_model_options(Current.user&.default_model)

    if Current.user && @model_options.blank? && Rails.configuration.x.detect_local_models
      LlmEndpoint.sync_all(local_only: true)
      @model_options = helpers.grouped_model_options(Current.user.default_model)
    end
    @starter_prompts = StarterPrompt.for(Current.user)
  end

  def create
    if message_content.present?
      @chat = Current.user.chats.new.apply_settings(**composer_settings)
      @chat.respond_later(message_content, files: uploaded_files)
      redirect_to @chat
    else
      redirect_to new_chat_path, alert: "Type a message to start."
    end
  end

  def show
    @approvals = @chat.open_approvals
    @responding = @chat.responding? || @chat.starting?
  end

  def update
    @chat.update!(title: params.expect(chat: [ :title ])[:title])
    redirect_to @chat
  end

  def destroy
    @chat.destroy!
    redirect_to new_chat_path, status: :see_other
  end

  private

  def set_chat
    @chat = Current.user.chats.find_by!(public_id: params[:id])
  end
end
