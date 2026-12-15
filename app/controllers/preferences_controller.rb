class PreferencesController < ApplicationController
  layout "settings"

  before_action -> { @user = Current.user }

  def show
  end

  def update
    if @user.update(params.expect(user: %i[default_model default_mode custom_instructions]))
      redirect_to preferences_path, notice: "Preferences saved."
    else
      render :show, status: :unprocessable_content
    end
  end
end
