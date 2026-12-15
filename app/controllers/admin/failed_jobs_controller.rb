# Jobs that raised, kept by Solid Queue until they're retried or discarded. Their arguments aren't
# shown, since they can hold what people wrote.
class Admin::FailedJobsController < Admin::BaseController
  before_action :set_failure, only: %i[update destroy]

  def index
    if solid_queue?
      failures = SolidQueue::FailedExecution.all
      @count = failures.count
      @failures = failures.includes(:job).order(created_at: :desc).limit(100)
    end
  end

  # Retry
  def update
    @failure.retry
    redirect_to admin_failed_jobs_path, notice: "Queued again."
  end

  def destroy
    @failure.discard
    redirect_to admin_failed_jobs_path, notice: "Discarded.", status: :see_other
  end

  private

  # Development runs jobs inside the web server, which keeps no record of failures.
  def solid_queue?
    ActiveJob::Base.queue_adapter_name == "solid_queue"
  end

  def set_failure
    raise ActiveRecord::RecordNotFound unless solid_queue?

    @failure = SolidQueue::FailedExecution.find(params[:id])
  end
end
