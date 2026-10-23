class ProviderKeysController < ApplicationController
  def create
    key = Current.user.provider_keys.find_or_initialize_by(provider: params.dig(:provider_key, :provider))
    key.api_key = params.dig(:provider_key, :api_key).to_s.strip

    if key.save
      redirect_back_or_to models_path, notice: "#{key.label} key saved. Its models are in the model picker."
    else
      redirect_back_or_to models_path, alert: key.errors.full_messages.to_sentence
    end
  end

  def destroy
    key = Current.user.provider_keys.find(params[:id])
    key.destroy!
    redirect_to models_path, notice: "#{key.label} key removed.", status: :see_other
  end
end
