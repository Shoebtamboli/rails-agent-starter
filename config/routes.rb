Rails.application.routes.draw do
  resource :session, only: %i[new create destroy]
  resources :passwords, param: :token, only: %i[new create edit update]
  resource :registration, only: %i[new create]
  resources :email_verifications, param: :token, only: %i[show update]
  root "chats#new"

  resources :chats, only: %i[index new create show update destroy] do
    resources :messages, only: :create
    resources :approvals, only: :update, constraints: { id: /[^\/]+/ } # ids are the provider's tool call ids

    scope module: :chats do
      resource :cancellation, only: :create
      resource :regeneration, only: :create
      resource :plan_approval, only: :create
      resource :context, only: :show
    end
  end

  # Agents in app/agents, by slug (clinical_notes). Runs stream back to the page; nothing is saved.
  resources :agents, only: %i[index show], param: :slug do
    resource :run, only: :create, module: :agents
  end

  resources :scheduled_tasks, except: :show do
    resource :run, only: :create, module: :scheduled_tasks
  end

  get "settings", to: redirect("/settings/account"), as: :settings
  scope "settings" do
    resource :account, only: %i[show update destroy] do
      resource :other_sessions, only: :destroy, module: :accounts
    end
    resource :preferences, only: %i[show update]
    resource :usage, only: :show
    resources :memories, only: %i[index create destroy]
    namespace :memories do
      resource :switch, only: :update
    end

    resources :connectors, except: :show do
      resource :check, only: :create, module: :connectors
      resource :sign_in, only: :create, module: :connectors
    end
    namespace :connectors do
      resource :directory, only: :show
    end
    # One fixed callback URL: ruby_llm registers one OAuth client per server and callback URL, shared by all users.
    get "connectors/sign_in/callback", to: "connectors/sign_ins#show", as: :connector_sign_in_callback

    resource :google_account, only: %i[create destroy]
    # The redirect URI registered with the Google OAuth client.
    get "google_account/callback", to: "google_accounts#show", as: :google_account_callback

    resources :skills, only: :index
    resources :provider_keys, only: %i[create destroy]
    resources :models, only: :index
    resource :endpoint_sync, only: :create
  end

  # Admins only (User#admin): see Admin::BaseController.
  get "admin", to: redirect("/admin/users"), as: :admin
  namespace :admin do
    resources :users, only: %i[index update]
    resources :failed_jobs, only: %i[index update destroy]
  end

  get "up" => "rails/health#show", as: :rails_health_check
end
