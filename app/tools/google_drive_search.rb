# Searches the chat user's Google Drive (see GoogleAccount). Built per chat with that user's
# account by Chat#prepare when the chat has Google Drive on, so one user never reaches another's files.
class GoogleDriveSearch < ApplicationTool
  description "Searches the user's Google Drive for files whose name or contents match a query. " \
              "Returns each file's id, name, type, last change and link; read one with google_drive_read."
  parameter :query, description: "Words to look for, such as 'Q3 budget'"
  parameter :limit, type: :integer, description: "How many files to return, 1 to 25. Defaults to 10.", required: false
  read_only

  def initialize(account)
    @account = account
    super()
  end

  def execute(query:, limit: 10)
    @account.drive.search(query, limit: limit.to_i)
  end
end
