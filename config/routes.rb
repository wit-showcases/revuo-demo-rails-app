Rails.application.routes.draw do
  get "health", to: "health#show"

  root to: "health#show"

  # RESTful resources
  resources :projects do
    resources :tasks, only: [:index, :create]

    member do
      post :archive
    end

    collection do
      get :stats
    end
  end

  # BUG: Non-RESTful routes mixed in — inconsistent API design
  get "/get-tasks/:project_id", to: "tasks#index"
  post "/update-task/:id", to: "tasks#update"
  get "/search-tasks", to: "tasks#search"
  post "/bulk-update-tasks", to: "tasks#bulk_update"
  post "/assign-task/:id", to: "tasks#assign"

  resources :tasks, only: [:show, :update, :destroy]
end
