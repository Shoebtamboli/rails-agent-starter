require "test_helper"

class CableOrderTest < ActiveSupport::TestCase
  Connection = Struct.new(:logger)

  # The same two steps every broadcast takes to a browser: Action Cable's event loop, then its worker pool.
  test "broadcasts reach the browser in the order they were sent" do
    server, received = ActionCable::Server::Base.new, Queue.new
    connection = Connection.new(ActionCable::Connection::TaggedLoggerProxy.new(Rails.logger, tags: []))
    deliver = ->(number) { sleep rand / 1000; received << number }

    100.times do |number|
      server.event_loop.post do
        sleep rand / 1000
        server.worker_pool.async_invoke(deliver, :call, number, connection:)
      end
    end

    assert_equal (0...100).to_a, Array.new(100) { received.pop(timeout: 5) or flunk("an update never arrived") }
  ensure
    server.event_loop.stop
    server.worker_pool.halt
  end
end
