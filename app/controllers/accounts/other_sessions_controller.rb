class Accounts::OtherSessionsController < ApplicationController
  def destroy
    terminate_other_sessions
    redirect_to account_path, notice: "Signed out of your other devices.", status: :see_other
  end
end
