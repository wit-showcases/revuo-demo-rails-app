class AdminController < ApplicationController
  # BUG: No admin role check — anyone can access admin endpoints
  # Should have: before_action :require_admin!

  def dashboard
    stats = {
      total_users: User.count,
      active_users: User.where(active: true).count,
      total_projects: Project.count,
      total_tasks: Task.count,
      completed_tasks: Task.where(status: "done").count,
      overdue_tasks: Task.where("due_date < ?", Date.current).where.not(status: "done").count
    }

    render json: { dashboard: stats }
  end

  def users
    # BUG: Raw SQL with string interpolation — SQL injection
    role_filter = params[:role]
    if role_filter.present?
      users = ActiveRecord::Base.connection.execute(
        "SELECT * FROM users WHERE role = '#{role_filter}'"
      )
    else
      users = User.all
    end

    render json: { users: users }
  end

  def user_activity
    user = User.find(params[:id])

    # BUG: Performance — Ruby-side aggregation instead of SQL
    projects = user.projects.to_a
    project_stats = projects.map do |project|
      tasks = project.tasks.to_a
      {
        project_id: project.id,
        project_name: project.name,
        total_tasks: tasks.length,
        completed_tasks: tasks.select { |t| t.status == "done" }.length,
        overdue_tasks: tasks.select { |t| t.overdue? }.length,
        avg_estimated_hours: tasks.map { |t| t.estimated_hours || 0 }.sum.to_f / [tasks.length, 1].max
      }
    end

    render json: {
      user: { id: user.id, name: user.name, email: user.email },
      activity: project_stats
    }
  end

  def project_report
    # BUG: Performance — loads everything into memory, Ruby-side grouping
    all_tasks = Task.includes(:project, :assignee).to_a

    by_status = all_tasks.group_by(&:status).transform_values(&:count)
    by_priority = all_tasks.group_by(&:priority).transform_values(&:count)

    by_project = all_tasks.group_by { |t| t.project.name }.map do |name, tasks|
      {
        project: name,
        total: tasks.count,
        completed: tasks.count { |t| t.status == "done" },
        overdue: tasks.count { |t| t.overdue? }
      }
    end

    by_assignee = all_tasks.group_by { |t| t.assignee&.name || "Unassigned" }.map do |name, tasks|
      {
        assignee: name,
        total: tasks.count,
        completed: tasks.count { |t| t.status == "done" }
      }
    end

    render json: {
      report: {
        by_status: by_status,
        by_priority: by_priority,
        by_project: by_project,
        by_assignee: by_assignee,
        generated_at: Time.current.iso8601
      }
    }
  end

  def update_user_role
    user = User.find(params[:id])
    new_role = params[:role]

    # BUG: No validation of role value — could set arbitrary role
    user.update!(role: new_role)

    render json: { user: user.as_json(only: [:id, :name, :email, :role]) }
  end

  def bulk_deactivate
    user_ids = params[:user_ids] || []

    # BUG: No ownership protection — could deactivate admin accounts
    User.where(id: user_ids).update_all(active: false, updated_at: Time.current)

    render json: { deactivated: user_ids.length }
  end

  def system_health
    checks = {}

    # Database check
    begin
      ActiveRecord::Base.connection.execute("SELECT 1")
      checks[:database] = "ok"
    rescue => e
      checks[:database] = "error: #{e.message}"
    end

    # BUG: Exposes internal system information
    checks[:ruby_version] = RUBY_VERSION
    checks[:rails_version] = Rails::VERSION::STRING
    checks[:database_size] = ActiveRecord::Base.connection.execute(
      "SELECT pg_database_size(current_database())"
    ).first["pg_database_size"]
    checks[:table_counts] = {
      users: User.count,
      projects: Project.count,
      tasks: Task.count
    }
    checks[:environment] = Rails.env
    checks[:server_time] = Time.current.iso8601

    render json: { health: checks }
  end

  def export_users
    # BUG: No pagination, loads all users with associations
    users = User.includes(:projects, :assigned_tasks).to_a

    csv_data = users.map do |user|
      {
        id: user.id,
        name: user.name,
        email: user.email,
        role: user.role,
        active: user.active,
        project_count: user.projects.length,
        task_count: user.assigned_tasks.length,
        created_at: user.created_at
      }
    end

    render json: { users: csv_data, exported_at: Time.current.iso8601 }
  end

  def audit_log
    # BUG: Placeholder that returns fake data — dead code / incomplete feature
    page = params[:page]&.to_i || 1
    per_page = params[:per_page]&.to_i || 50

    render json: {
      audit_entries: [],
      page: page,
      per_page: per_page,
      total: 0,
      message: "Audit logging not yet implemented"
    }
  end

  private

  # Dead code — method defined but never called
  def require_admin!
    unless current_user&.admin_or_owner?
      render json: { error: "Forbidden" }, status: :forbidden
    end
  end

  # Dead code — never used
  def log_admin_action(action, details = {})
    Rails.logger.info "ADMIN_ACTION: #{action} by user=#{current_user&.id} details=#{details.to_json}"
  end
end
