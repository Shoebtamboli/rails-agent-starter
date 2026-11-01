Rails.application.routes.draw do
  resource :session, only: %i[new create destroy]
  resources :passwords, param: :token, only: %i[new create edit update]
  resource :registration, only: %i[new create]
  root "chats#new"

  resources :chats, only: %i[index new create show update destroy] do
    resources :messages, only: :create
    resources :approvals, only: :update

    scope module: :chats do
      resource :cancellation, only: :create
      resource :regeneration, only: :create
      resource :plan_approval, only: :create
    end
  end

  get "settings", to: redirect("/settings/account"), as: :settings
  scope "settings" do
    resource :account, only: %i[show update destroy] do
      resource :other_sessions, only: :destroy, module: :accounts
    end
    resource :usage, only: :show

    resources :connectors, except: :show do
      resource :check, only: :create, module: :connectors
    end

    resources :skills, only: :index
    resources :provider_keys, only: %i[create destroy]
    resources :models, only: :index
    resource :endpoint_sync, only: :create
  end

  get "up" => "rails/health#show", as: :rails_health_check
end
