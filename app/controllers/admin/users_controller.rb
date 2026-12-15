class Admin::UsersController < Admin::BaseController
  LIMIT = 100

  # ponytail: the newest 100 and an email filter; add paging if that's not enough.
  def index
    @query = params[:email].to_s.strip
    matching = User.where(User.arel_table[:email_address].matches("%#{User.sanitize_sql_like(@query)}%", "\\"))
    @matching_count = matching.count
    @users = matching.order(created_at: :desc).limit(LIMIT)

    ids = @users.map(&:id)
    @chat_counts = Chat.where(user_id: ids).group(:user_id).count
    @last_chats = Chat.where(user_id: ids).group(:user_id).maximum(:created_at)
    @spending = User.monthly_spending(@users)
    @totals = UsageReport.new(RubyLLM::ActiveRecord::Usage.where(created_at: Time.current.all_month)).totals
  end

  def update
    user = User.find(params[:id])
    if user.update(params.expect(user: [ :budget_override ]))
      redirect_to admin_users_path, notice: "Saved the budget for #{user.email_address}."
    else
      redirect_to admin_users_path, alert: "The budget must be an amount of 0 or more, or blank for the default."
    end
  end
end
