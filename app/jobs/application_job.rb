class ApplicationJob < ActiveJob::Base
  # A job enqueued inside a transaction waits for the commit, so it sees the rows it needs.
  self.enqueue_after_transaction_commit = true

  # Job arguments include messages and agent input, so they stay out of the logs.
  self.log_arguments = false

  discard_on ActiveJob::DeserializationError
end
