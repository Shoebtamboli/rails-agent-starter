# Every minute in production: see config/recurring.yml.
class RunDueTasksJob < ApplicationJob
  def perform
    ScheduledTask.run_due
  end
end
