# The link in the confirmation email. It opens a page with a button, as mail scanners open links by themselves.
# Confirming doesn't sign in: someone else may have signed up with this address, and they chose the password.
class EmailVerificationsController < ApplicationController
  allow_unauthenticated_access
  before_action :set_user_by_token

  def show
  end

  def update
    @user.update!(email_verified: true)
    redirect_to new_session_path, notice: "Email confirmed. Sign in to continue."
  end

  private

  def set_user_by_token
    @user = User.find_by_token_for(:email_verification, params[:token])
    redirect_to new_session_path, alert: "That link is invalid or has expired. Sign in to get a new one." unless @user
  end
end
