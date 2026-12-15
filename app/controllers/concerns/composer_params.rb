# What the composer form sends: the message, its files, and the chat settings beside it.
module ComposerParams
  # Size and type limits from attachments in config/llm.yml. Types are patterns like image/* or application/pdf.
  def self.max_attachment_size
    (Rails.configuration.x.llm.dig(:attachments, :max_size_mb) || 25).to_f.megabytes
  end

  def self.attachment_types
    Array(Rails.configuration.x.llm.dig(:attachments, :types)).map(&:to_s)
  end

  # ponytail: trusts the browser's content type, which the composer's accept= already narrows.
  # Check the bytes (Marcel) if a wrong type could do harm in your app.
  def self.allowed_attachment?(file)
    file.is_a?(ActionDispatch::Http::UploadedFile) && file.size <= max_attachment_size &&
      (attachment_types.empty? || attachment_types.any? { |type| File.fnmatch?(type, file.content_type.to_s) })
  end

  private

  def message_content
    params[:content].to_s.strip
  end

  def composer_settings
    params.permit(:model, :mode, :web_search, :think, :think_effort, :run_code, skill_names: [], connector_ids: []).to_h.symbolize_keys
  end

  # Uploads only: never a String, which Active Storage would treat as a path or URL.
  def uploaded_files
    Array(params[:attachments]).select { |file| ComposerParams.allowed_attachment?(file) }
  end
end
