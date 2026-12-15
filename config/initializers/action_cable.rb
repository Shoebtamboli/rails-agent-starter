# Deliver live updates in the order they were sent. Action Cable hands each one to a pool of 10
# threads, then to a pool of 4, so two sent close together could arrive swapped: a message's "append"
# after its "replace" left an empty bubble in the chat. One thread each keeps the order; they only
# pass messages on, so slow work belongs in jobs, not in channels.
Rails.application.config.action_cable.worker_pool_size = 1

# ponytail: presets a private variable, as Rails has no setting for this pool.
# test/integration/cable_order_test.rb fails if a Rails upgrade changes it.
ActionCable::Connection::StreamEventLoop.prepend(Module.new do
  def initialize
    super
    @executor = Concurrent::SingleThreadExecutor.new
  end
end)
