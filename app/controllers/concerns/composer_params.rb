# What the composer form sends: the message, its files, and the chat settings beside it.
module ComposerParams
  MAX_ATTACHMENT_SIZE = 25.megabytes

  private

  def message_content
    params[:content].to_s.strip
  end

  def composer_settings
    params.permit(:model, :mode, :web_search, :think, :run_code, skill_names: [], connector_ids: []).to_h.symbolize_keys
  end

  # Uploads only: never a String, which Active Storage would treat as a path or URL.
  def uploaded_files
    Array(params[:attachments]).select do |file|
      file.is_a?(ActionDispatch::Http::UploadedFile) && file.size <= MAX_ATTACHMENT_SIZE
    end
  end
end
