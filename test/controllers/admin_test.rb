require "test_helper"

class AdminTest < ActionDispatch::IntegrationTest
  setup do
    @admin, @user = users(:one), users(:two)
    @admin.update!(admin: true)
    sign_in_as @admin
  end

  test "the pages don't exist for anyone else, and nobody can make themselves an admin" do
    sign_in_as @user
    get admin_users_path
    assert_response :not_found
    patch admin_user_path(@user), params: { user: { budget_override: 1000 } }
    assert_response :not_found
    get admin_failed_jobs_path
    assert_response :not_found
    get root_path
    assert_select "a[href=?]", admin_users_path, count: 0

    patch preferences_path, params: { user: { admin: true, budget_override: 1000 } }
    assert_equal [ false, nil ], @user.reload.values_at(:admin, :budget_override)

    sign_out
    get admin_users_path
    assert_redirected_to new_session_path
  end

  test "lists users with their spending on the app's keys, but not what they write" do
    @user.chats.create!(model: "test-model", provider: "openai", title: "Private matter")
    record(@user, "openai", 1.5)
    record(@user, "anthropic", 9)
    @user.provider_keys.create!(provider: "anthropic", api_key: "their-own-key")

    get admin_users_path
    assert_select "tr", text: /two@example.com.*\$1\.50/m
    assert_equal @user.monthly_spend, User.monthly_spending([ @user, @admin ])[@user.id]
    assert_not_includes response.body, "Private matter"

    get admin_users_path(email: "TWO@")
    assert_select "tbody tr", 1
    get admin_users_path(email: "%")
    assert_select "tbody tr", 0
  end

  test "a user's budget replaces the app's, and blank restores it" do
    Rails.configuration.x.llm[:monthly_budget] = 10
    record(@user, "openai", 3)

    patch admin_user_path(@user), params: { user: { budget_override: "2.50", admin: true } }
    assert_equal 2.5, @user.reload.monthly_budget
    assert @user.budget_reached?
    assert_not @user.admin?

    patch admin_user_path(@user), params: { user: { budget_override: "0" } }
    assert_equal 0, @user.reload.monthly_budget

    patch admin_user_path(@user), params: { user: { budget_override: "-1" } }
    assert_match(/0 or more/, flash[:alert])

    patch admin_user_path(@user), params: { user: { budget_override: "" } }
    assert_equal 10, @user.reload.monthly_budget
  ensure
    Rails.configuration.x.llm[:monthly_budget] = nil
  end

  test "without Solid Queue the failed jobs page says where failures are" do
    get admin_failed_jobs_path
    assert_select "p", text: /only in the log/
  end

  test "failed jobs can be retried or discarded, and their arguments aren't shown" do
    with_solid_queue do
      2.times { failed_job(AgentRunJob.new("what the user wrote")) }
      get admin_failed_jobs_path
      assert_select "p", text: /AgentRunJob/, count: 2
      assert_select "p", text: /RuntimeError: model crashed/, count: 2
      assert_not_includes response.body, "what the user wrote"

      retried, discarded = SolidQueue::FailedExecution.order(:id).to_a
      patch admin_failed_job_path(retried)
      assert SolidQueue::ReadyExecution.exists?(job_id: retried.job_id)
      delete admin_failed_job_path(discarded)
      assert_not SolidQueue::Job.exists?(discarded.job_id)
      assert_empty SolidQueue::FailedExecution.all
    end
  end

  private

  def record(user, provider, cost)
    RubyLLM::ActiveRecord::Usage.create!(owner: user, operation: "chat", provider:, model: "test-model", status: "succeeded", total_cost: cost)
  end

  def failed_job(job)
    SolidQueue::Job.enqueue(job).failed_with(RuntimeError.new("model crashed"))
  end

  # Only production has Solid Queue's tables. These go when the test's transaction rolls back.
  def with_solid_queue
    ActiveRecord::Migration.suppress_messages do
      schema = Rails.root.join("db/queue_schema.rb").read[/do\n(.*)^end/m, 1]
      ActiveRecord::Base.connection.instance_eval(schema)
    end

    original, ActiveJob::Base.queue_adapter = ActiveJob::Base.queue_adapter, :solid_queue
    yield
  ensure
    ActiveJob::Base.queue_adapter = original if original
  end
end
