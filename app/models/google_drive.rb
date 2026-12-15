# Read-only access to one user's Google Drive, through their GoogleAccount. Used by the
# google_drive_search and google_drive_read tools; errors come back as { error: } for the model.
class GoogleDrive
  API = "https://www.googleapis.com/drive/v3".freeze
  MAX_CHARACTERS = 40_000 # of a file's text sent to the model

  # Google's own formats, exported as text the model can read.
  EXPORTS = {
    "application/vnd.google-apps.document" => "text/plain",
    "application/vnd.google-apps.spreadsheet" => "text/csv",
    "application/vnd.google-apps.presentation" => "text/plain"
  }.freeze
  TEXT_TYPES = %r{\A(text/|application/(json|xml|csv|x-yaml|javascript))}

  def initialize(account)
    @account = account
  end

  # Files whose name or contents match +query+, newest first.
  def search(query, limit: 10)
    escaped = query.to_s.gsub("\\", "\\\\\\\\").gsub("'", "\\\\'")
    files = get("files", { q: "fullText contains '#{escaped}' and trashed = false", pageSize: limit.clamp(1, 25),
                           orderBy: "modifiedTime desc", fields: "files(id,name,mimeType,modifiedTime,webViewLink)" })
    files.is_a?(Hash) && files[:error] ? files : { files: files.fetch("files", []) }
  end

  def read(file_id)
    file = get("files/#{ERB::Util.url_encode(file_id)}", { fields: "id,name,mimeType,webViewLink" })
    return file if file[:error]

    mime = file["mimeType"]
    text =
      if (export = EXPORTS[mime]) then get("files/#{ERB::Util.url_encode(file_id)}/export", { mimeType: export }, raw: true)
      elsif mime.match?(TEXT_TYPES) then get("files/#{ERB::Util.url_encode(file_id)}", { alt: "media" }, raw: true)
      else return { error: "#{file["name"]} is a #{mime} file, which these tools can't read as text. Its link: #{file["webViewLink"]}" }
      end
    return text if text.is_a?(Hash)

    { name: file["name"], link: file["webViewLink"], truncated: text.size > MAX_CHARACTERS, text: text.first(MAX_CHARACTERS) }
  end

  private

  def get(path, params = {}, raw: false)
    response = GoogleAccount.http.get("#{API}/#{path}", params, "Authorization" => "Bearer #{@account.fresh_access_token}")
    return { error: "Google Drive answered #{response.status}: #{error_message(response)}" } unless response.success?

    raw ? response.body.to_s.force_encoding(Encoding::UTF_8).scrub : JSON.parse(response.body)
  rescue GoogleAccount::Error, Faraday::Error => error
    { error: error.message }
  end

  def error_message(response)
    JSON.parse(response.body).dig("error", "message")
  rescue JSON::ParserError
    response.reason_phrase
  end
end
