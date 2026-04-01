Rails.application.routes.draw do
  get "health", to: "health#show"

  root to: "health#show"

  # Authentication
  post "/auth/login", to: "auth#login"
  post "/auth/logout", to: "auth#logout"
  post "/auth/forgot_password", to: "auth#forgot_password"
  post "/auth/reset_password", to: "auth#reset_password"
  get "/auth/verify_token", to: "auth#verify_token"

  # Users
  resources :users do
    collection do
      get :search
    end
    member do
      post :deactivate
    end
  end
  get "/me", to: "users#me"
end
