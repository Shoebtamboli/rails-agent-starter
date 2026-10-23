class AccountsController < ApplicationController
  layout "settings"

  def show
    @user = Current.user
  end

  def update
    @user = Current.user

    if @user.update(account_params)
      sign_out_other_sessions if account_params[:password].present?
      redirect_to account_path, notice: "Account updated."
    else
      render :show, status: :unprocessable_content
    end
  end

  def other_sessions
    sign_out_other_sessions
    redirect_to account_path, notice: "Signed out of your other devices."
  end

  # Deletes the user with their chats, connectors, sessions and usage.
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

  # has_secure_password only checks password_challenge when it is present,
  # so it is always sent: a request that leaves it out fails instead of
  # skipping the check.
  def account_params
    params.expect(user: %i[email_address password password_confirmation password_challenge]).tap do |attributes|
      attributes[:password_challenge] = attributes[:password_challenge].to_s
    end
  end

  def sign_out_other_sessions
    Current.user.sessions.where.not(id: Current.session.id).destroy_all
  end
end
