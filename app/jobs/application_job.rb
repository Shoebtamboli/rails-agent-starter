class ApplicationJob < ActiveJob::Base
  # A job enqueued inside a transaction waits for the commit, so it sees the rows it needs.
  self.enqueue_after_transaction_commit = true

  discard_on ActiveJob::DeserializationError
end
