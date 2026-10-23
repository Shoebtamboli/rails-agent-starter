Rails.application.routes.draw do
  resource :session
  resources :passwords, param: :token
  resource :registration, only: %i[new create]
  root "chats#new"

  resources :chats, only: %i[index new create show update destroy] do
    resources :messages, only: :create
    resources :approvals, only: :update
    member do
      post :run_plan
      post :cancel
      post :regenerate
    end
  end

  get "settings", to: redirect("/settings/account"), as: :settings
  scope "settings" do
    resource :account, only: %i[show update destroy] do
      delete :other_sessions
    end
    resource :usage, only: :show

    resources :connectors, except: :show do
      post :check, on: :member
    end

    resources :skills, only: :index

    resources :provider_keys, only: %i[create destroy]

    resources :models, only: :index do
      post :sync, on: :collection
    end
  end

  get "up" => "rails/health#show", as: :rails_health_check
end
