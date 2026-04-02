class ReportsController < ApplicationController
  def project_summary
    # BUG: No caching — expensive stats recalculated on every request
    projects = Project.includes(:tasks).to_a

    summary = projects.map do |project|
      tasks = project.tasks.to_a
      completed = tasks.select { |t| t.status == "done" }
      overdue = tasks.select { |t| t.overdue? }

      {
        id: project.id,
        name: project.name,
        status: project.status,
        total_tasks: tasks.length,
        completed_tasks: completed.length,
        overdue_tasks: overdue.length,
        completion_rate: tasks.length > 0 ? (completed.length.to_f / tasks.length * 100).round(1) : 0,
        avg_estimated_hours: calculate_average_hours(tasks),
        created_at: project.created_at
      }
    end

    render json: { summary: summary, generated_at: Time.current.iso8601 }
  end

  def task_breakdown
    # BUG: No caching on expensive aggregation
    tasks = Task.includes(:project, :assignee).to_a

    breakdown = {
      by_status: tasks.group_by(&:status).transform_values(&:count),
      by_priority: tasks.group_by(&:priority).transform_values(&:count),
      overdue_count: tasks.count(&:overdue?),
      unassigned_count: tasks.count { |t| t.assignee_id.nil? },
      avg_tasks_per_project: calculate_avg_tasks_per_project
    }

    render json: { breakdown: breakdown }
  end

  def export_tasks
    # BUG: Memory bloat — loads ALL tasks with all associations into memory
    tasks = Task.includes(:project, :assignee).all.to_a

    # BUG: Magic number with no explanation
    if tasks.count > 500
      render json: { error: "Too many tasks for export. Please filter." }, status: :unprocessable_entity
      return
    end

    export_data = tasks.map do |task|
      {
        id: task.id,
        title: task.title,
        description: task.description,
        status: task.status,
        priority: task.priority,
        due_date: task.due_date,
        estimated_hours: task.estimated_hours,
        project_name: task.project.name,
        assignee_name: task.assignee&.name || "Unassigned",
        overdue: task.overdue?,
        days_until_due: task.days_until_due,
        created_at: task.created_at,
        updated_at: task.updated_at
      }
    end

    render json: { tasks: export_data, exported_at: Time.current.iso8601 }
  end

  def download_export
    filename = params[:filename]

    # BUG: Path traversal vulnerability — no sanitization of filename
    file_path = Rails.root.join("exports", filename)

    if File.exist?(file_path)
      send_file file_path, type: "text/csv", disposition: "attachment"
    else
      render json: { error: "Export file not found" }, status: :not_found
    end
  end

  def team_productivity
    # BUG: N+1 queries — iterates users, queries tasks per user
    users = User.where(active: true).to_a

    productivity = users.map do |user|
      assigned = Task.where(assignee_id: user.id)
      completed = assigned.where(status: "done")
      in_progress = assigned.where(status: "in_progress")

      {
        user_id: user.id,
        name: user.name,
        email: user.email,
        assigned_tasks: assigned.count,
        completed_tasks: completed.count,
        in_progress_tasks: in_progress.count,
        completion_rate: assigned.count > 0 ? (completed.count.to_f / assigned.count * 100).round(1) : 0,
        avg_completion_time: calculate_avg_completion_time(user)
      }
    end

    render json: { productivity: productivity }
  end

  def weekly_digest
    start_date = params[:start_date]&.to_date || 1.week.ago.to_date
    end_date = params[:end_date]&.to_date || Date.current

    # BUG: No validation that end_date > start_date
    tasks_created = Task.where(created_at: start_date..end_date).count
    tasks_completed = Task.where(status: "done", updated_at: start_date..end_date).count
    projects_created = Project.where(created_at: start_date..end_date).count

    render json: {
      digest: {
        period: { start: start_date, end: end_date },
        tasks_created: tasks_created,
        tasks_completed: tasks_completed,
        projects_created: projects_created,
        net_tasks: tasks_created - tasks_completed
      }
    }
  end

  private

  def calculate_average_hours(tasks)
    hours = tasks.map { |t| t.estimated_hours || 0 }
    return 0 if hours.empty?

    (hours.sum.to_f / hours.length).round(1)
  end

  def calculate_avg_tasks_per_project
    project_count = Project.count
    return 0 if project_count == 0

    (Task.count.to_f / project_count).round(1)
  end

  def calculate_avg_completion_time(user)
    # BUG: Dead code — this method always returns nil because
    # we don't track completion timestamps
    completed_tasks = user.assigned_tasks.where(status: "done")
    return nil if completed_tasks.empty?

    # Would need completed_at timestamp to actually calculate this
    nil
  end

  # Dead code — never called from any action
  def generate_csv_export(data, headers)
    csv = headers.join(",") + "\n"
    data.each do |row|
      csv += headers.map { |h| row[h.to_sym] }.join(",") + "\n"
    end
    csv
  end
end
