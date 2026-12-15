# Prompts that run on a schedule, each run as a new chat. See ScheduledTask.
class ScheduledTasksController < ApplicationController
  before_action :set_task, only: %i[edit update destroy]

  def index
    @tasks = Current.user.scheduled_tasks.includes(:last_chat).order(:title)
  end

  def new
    @task = Current.user.scheduled_tasks.new(model: Current.user.default_model, mode: Current.user.default_mode || "auto")
  end

  def create
    @task = Current.user.scheduled_tasks.new(task_params)
    if @task.save
      redirect_to scheduled_tasks_path, notice: "Scheduled #{@task.title}."
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
  end

  def update
    if @task.update(task_params)
      redirect_to scheduled_tasks_path, notice: "Saved #{@task.title}."
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    @task.destroy!
    redirect_to scheduled_tasks_path, notice: "Deleted #{@task.title}. Its chats are kept.", status: :see_other
  end

  private

  def set_task
    @task = Current.user.scheduled_tasks.find(params[:id])
  end

  def task_params
    params.expect(scheduled_task: [ :title, :prompt, :frequency, :run_time, :weekday, :time_zone, :model, :mode, :enabled, skill_names: [], connector_ids: [] ])
  end
end
