class ApplicationController < ActionController::Base
  include Authentication

  allow_browser versions: :modern
  stale_when_importmap_changes

  before_action :load_sidebar_chats

  MAX_ATTACHMENT_SIZE = 25.megabytes

  private

  def load_sidebar_chats
    @sidebar_chats = Current.user.chats.order(created_at: :desc).limit(50).with_opener_content if authenticated?
  end

  def message_content
    params[:content].to_s.strip
  end

  def composer_settings
    params.permit(:model, :mode, :web_search, :run_code, skill_names: [], connector_ids: []).to_h.symbolize_keys
  end

  # Uploads only: never a String, which Active Storage would treat as a path or URL.
  def uploaded_files
    Array(params[:attachments]).select do |file|
      file.is_a?(ActionDispatch::Http::UploadedFile) && file.size <= MAX_ATTACHMENT_SIZE
    end
  end
end
