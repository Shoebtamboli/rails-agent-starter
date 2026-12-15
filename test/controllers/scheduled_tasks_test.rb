require "test_helper"

class ScheduledTasksTest < ActionDispatch::IntegrationTest
  setup { sign_in_as users(:one) }

  test "create, pause, edit, run now and delete a task" do
    get new_scheduled_task_path
    assert_select "select[name='scheduled_task[time_zone]'][data-controller=time-zone]"

    post scheduled_tasks_path, params: { scheduled_task: task_attributes(frequency: "weekly", weekday: 1, skill_names: [ "" ]) }
    task = users(:one).scheduled_tasks.sole
    assert_redirected_to scheduled_tasks_path

    get scheduled_tasks_path
    assert_select "li", text: /Every Monday at 08:30 \(Europe\/Berlin\)/

    patch scheduled_task_path(task), params: { scheduled_task: { enabled: false } }
    get scheduled_tasks_path
    assert_select "li", text: /paused/

    get edit_scheduled_task_path(task)
    assert_select "option[selected][value='Europe/Berlin']"
    assert_select "input[type=time][value='08:30']"

    assert_enqueued_jobs(1, only: ChatResponseJob) { post scheduled_task_run_path(task) }
    assert_redirected_to chat_path(task.reload.last_chat)
    get scheduled_tasks_path
    assert_select "li a[href=?]", chat_path(task.last_chat), text: "Running"

    assert_no_difference("Chat.count") { delete scheduled_task_path(task) }
    assert_empty users(:one).scheduled_tasks
  end

  test "mistakes show on the form" do
    post scheduled_tasks_path, params: { scheduled_task: task_attributes(prompt: "") }
    assert_response :unprocessable_content
    assert_select "p", text: /Prompt can't be blank/
  end

  test "users can't see or touch each other's tasks" do
    task = users(:two).scheduled_tasks.create!(task_attributes)

    get scheduled_tasks_path
    assert_select "li", text: /Report/, count: 0
    get edit_scheduled_task_path(task)
    assert_response :not_found
    assert_no_enqueued_jobs { post scheduled_task_run_path(task) }
    assert_response :not_found
    delete scheduled_task_path(task)
    assert_response :not_found
  end

  private

  def task_attributes(**attributes)
    { title: "Report", prompt: "Write it.", frequency: "daily", run_time: "08:30", time_zone: "Europe/Berlin", model: "openai:test-model", mode: "auto", **attributes }
  end
end
