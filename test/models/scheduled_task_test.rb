require "test_helper"

class ScheduledTaskTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  test "the next run is the next matching time in the task's time zone" do
    friday = Time.utc(2026, 12, 18, 9) # 10:00 in Berlin

    assert_equal Time.utc(2026, 12, 18, 10), build(frequency: "hourly").next_occurrence(from: friday)
    assert_equal Time.utc(2026, 12, 19, 8), build(frequency: "daily").next_occurrence(from: friday)
    assert_equal Time.utc(2026, 12, 18, 10), build(frequency: "daily", run_time: "11:00").next_occurrence(from: friday)
    assert_equal Time.utc(2026, 12, 21, 8), build(frequency: "weekdays").next_occurrence(from: friday)
    assert_equal Time.utc(2026, 12, 25, 8), build(frequency: "weekly", weekday: 5).next_occurrence(from: friday)
  end

  test "a daily run keeps its local time when the clocks change" do
    before_change = Time.utc(2027, 3, 27, 12) # Berlin goes to summer time on March 28
    assert_equal Time.utc(2027, 3, 28, 7), build(frequency: "daily").next_occurrence(from: before_change)
  end

  test "a due task runs once as a new chat with its settings, however many runs were missed" do
    connector = users(:one).connectors.create!(name: "Mine", url: "http://localhost/mcp")
    others = users(:two).connectors.create!(name: "Theirs", url: "http://localhost/mcp")
    task = build(mode: "manual", connector_ids: [ connector.id, others.id ]).tap(&:save!)
    stale = nil

    travel_to 3.days.from_now do
      stale = ScheduledTask.find(task.id)
      assert_enqueued_jobs(1, only: ChatResponseJob) do
        ScheduledTask.run_due
        ScheduledTask.run_due
        stale.run_if_due # a second scheduler that loaded the task before the first ran it
      end
      assert_operator task.reload.next_run_at, :>, Time.current
    end

    chat = task.last_chat
    assert_equal [ users(:one), "manual", "test-model", [ connector.id ] ], [ chat.user, chat.mode, chat.model_id, chat.connector_ids ]
    assert_match(/\ADaily news · /, chat.title)
  end

  test "paused tasks don't run, and resuming waits for the next time" do
    task = build.tap(&:save!)
    task.update!(enabled: false)
    assert_nil task.next_run_at

    travel_to 3.days.from_now do
      assert_no_enqueued_jobs { ScheduledTask.run_due }
      task.update!(enabled: true)
      assert_operator task.next_run_at, :>, Time.current
    end
  end

  test "a task that can't start says why, and the others still run" do
    broken = build(title: "Broken", model: "openai:no-such-model").tap(&:save!)
    working = build.tap(&:save!)

    travel_to(3.days.from_now) { assert_enqueued_jobs(1, only: ChatResponseJob) { ScheduledTask.run_due } }

    assert_match(/Couldn't start: /, broken.reload.last_run_status)
    assert_equal "Running", travel_to(working.reload.last_run_at) { working.last_run_status }
  end

  test "bad schedules are refused, and each user has a limit" do
    assert_not build(run_time: "25:00").valid?
    assert_not build(time_zone: "Mars/Base").valid?
    assert_not build(frequency: "secondly").valid?
    assert_not build(model: "").valid?

    ScheduledTask::MAX_PER_USER.times { build.save! }
    assert_not build.valid?
  end

  private

  def build(**attributes)
    users(:one).scheduled_tasks.new(title: "Daily news", prompt: "What's new?", model: "openai:test-model", time_zone: "Europe/Berlin", **attributes)
  end
end
