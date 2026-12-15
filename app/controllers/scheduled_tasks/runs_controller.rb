# Run now: starts the task's chat and opens it. The schedule doesn't change.
class ScheduledTasks::RunsController < ApplicationController
  rate_limit to: Rails.configuration.x.llm[:messages_per_minute], within: 1.minute, by: -> { Current.user.id },
    with: -> { redirect_to scheduled_tasks_path, alert: "You're starting runs too quickly. Wait a minute and try again." }

  def create
    task = Current.user.scheduled_tasks.find(params[:scheduled_task_id])
    chat = task.run

    chat ? redirect_to(chat) : redirect_to(scheduled_tasks_path, alert: "Couldn't start #{task.title}: #{task.last_error}")
  end
end
