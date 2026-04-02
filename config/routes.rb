Rails.application.routes.draw do
  get "health", to: "health#show"

  root to: "health#show"

  # Admin endpoints
  namespace :admin, path: "/admin", module: nil, as: nil do
    # Using non-namespaced controller reference
  end

  scope "/admin" do
    get "/dashboard", to: "admin#dashboard"
    get "/users", to: "admin#users"
    get "/users/:id/activity", to: "admin#user_activity"
    patch "/users/:id/role", to: "admin#update_user_role"
    post "/users/bulk_deactivate", to: "admin#bulk_deactivate"
    get "/users/export", to: "admin#export_users"
    get "/project_report", to: "admin#project_report"
    get "/system_health", to: "admin#system_health"
    get "/audit_log", to: "admin#audit_log"
  end

  # Reports
  scope "/reports" do
    get "/project_summary", to: "reports#project_summary"
    get "/task_breakdown", to: "reports#task_breakdown"
    get "/export_tasks", to: "reports#export_tasks"
    get "/download/:filename", to: "reports#download_export"
    get "/team_productivity", to: "reports#team_productivity"
    get "/weekly_digest", to: "reports#weekly_digest"
  end
end
