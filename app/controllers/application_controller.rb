class ApplicationController < ActionController::Base
  include Authentication
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  before_action :load_sidebar_chats

  MAX_ATTACHMENT_SIZE = 25.megabytes

  private

  def load_sidebar_chats
    @sidebar_chats = Current.user.chats.order(created_at: :desc).limit(50).includes(:messages) if authenticated?
  end

  # Composer fields shared by "new chat" and "send message".
  def message_content
    params[:content].to_s.strip
  end

  def composer_settings
    params.permit(:model, :mode, :web_search, skill_names: [], connector_ids: []).to_h.symbolize_keys
  end

  # Only real uploads within the size limit. A String here would let a client
  # make the server read local paths or fetch URLs, so it is never accepted.
  def uploaded_files
    Array(params[:attachments]).select do |file|
      file.is_a?(ActionDispatch::Http::UploadedFile) && file.size <= MAX_ATTACHMENT_SIZE
    end
  end
end
