class AccountsController < ApplicationController
  layout "settings"

  before_action :set_account, only: %i[show update]
  # Both check the current password.
  rate_limit to: 10, within: 3.minutes, only: %i[update destroy],
    with: -> { redirect_to account_path, alert: "Try again later.", status: :see_other }

  def show
  end

  def update
    if @user.update(account_params)
      terminate_other_sessions if account_params[:password].present?
      redirect_to account_path, notice: "Account updated."
    else
      render :show, status: :unprocessable_content
    end
  end

  def destroy
    if Current.user.authenticate(params[:password_challenge].to_s)
      Current.user.destroy!
      cookies.delete(:session_id)
      redirect_to new_session_path, notice: "Your account was deleted.", status: :see_other
    else
      redirect_to account_path, alert: "That password is incorrect.", status: :see_other
    end
  end

  private

  def set_account
    @user = Current.user
    @other_sessions_count = @user.sessions_besides(Current.session).count
  end

  # has_secure_password skips a missing password_challenge, so it is never missing.
  def account_params
    params.expect(user: %i[email_address password password_confirmation password_challenge]).tap do |attributes|
      attributes[:password_challenge] = attributes[:password_challenge].to_s
    end
  end
end
