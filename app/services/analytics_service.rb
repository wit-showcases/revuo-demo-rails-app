class AnalyticsService
  attr_reader :organization_id

  def initialize(organization_id = nil)
    @organization_id = organization_id
  end

  def project_completion_rates
    projects = Project.includes(:tasks).all

    # BUG: N+1 in service — iterates projects, queries tasks per project
    projects.map do |project|
      total = project.tasks.count
      completed = project.tasks.where(status: "done").count

      {
        project_id: project.id,
        project_name: project.name,
        total_tasks: total,
        completed_tasks: completed,
        completion_rate: total > 0 ? (completed.to_f / total * 100).round(1) : 0
      }
    end
  end

  def user_workload_distribution
    users = User.where(active: true)

    users.map do |user|
      # BUG: N+1 — queries per user
      active_tasks = Task.where(assignee_id: user.id).where.not(status: "done")
      completed_tasks = Task.where(assignee_id: user.id, status: "done")

      {
        user_id: user.id,
        user_name: user.name,
        active_tasks: active_tasks.count,
        completed_tasks: completed_tasks.count,
        overdue_tasks: active_tasks.where("due_date < ?", Date.current).count,
        workload_score: calculate_workload_score(active_tasks)
      }
    end
  end

  def overdue_analysis
    overdue_tasks = Task.where("due_date < ?", Date.current)
                        .where.not(status: "done")
                        .includes(:project, :assignee)

    by_project = overdue_tasks.group_by { |t| t.project.name }
                              .transform_values(&:count)

    by_assignee = overdue_tasks.group_by { |t| t.assignee&.name || "Unassigned" }
                               .transform_values(&:count)

    by_priority = overdue_tasks.group_by(&:priority)
                               .transform_values(&:count)

    {
      total_overdue: overdue_tasks.count,
      by_project: by_project,
      by_assignee: by_assignee,
      by_priority: by_priority,
      oldest_overdue: overdue_tasks.min_by(&:due_date)&.as_json
    }
  end

  def velocity_metrics(days: 30)
    start_date = days.days.ago

    tasks_created = Task.where("created_at >= ?", start_date).count
    tasks_completed = Task.where(status: "done")
                          .where("updated_at >= ?", start_date)
                          .count

    {
      period_days: days,
      tasks_created: tasks_created,
      tasks_completed: tasks_completed,
      velocity: (tasks_completed.to_f / [days, 1].max).round(2),
      throughput_ratio: tasks_created > 0 ? (tasks_completed.to_f / tasks_created).round(2) : 0
    }
  end

  # BUG: Service knows about HTTP — references request/response objects
  def generate_report_for_request(request, response)
    format = request.params[:format] || "json"
    include_details = request.params[:include_details] == "true"

    report = {
      completion_rates: project_completion_rates,
      workload: user_workload_distribution,
      overdue: overdue_analysis,
      velocity: velocity_metrics
    }

    if include_details
      report[:detailed_tasks] = Task.includes(:project, :assignee).all.as_json
    end

    response.headers["X-Report-Generated"] = Time.current.iso8601
    report
  end

  # Dead code — method defined but never called from anywhere
  def historical_trend(months: 6)
    trends = (0...months).map do |i|
      month_start = i.months.ago.beginning_of_month
      month_end = i.months.ago.end_of_month

      {
        month: month_start.strftime("%Y-%m"),
        tasks_created: Task.where(created_at: month_start..month_end).count,
        tasks_completed: Task.where(status: "done", updated_at: month_start..month_end).count,
        projects_created: Project.where(created_at: month_start..month_end).count
      }
    end

    trends.reverse
  end

  # Dead code — never called
  def export_to_csv(data)
    return "" if data.empty?

    headers = data.first.keys
    csv = headers.join(",") + "\n"

    data.each do |row|
      csv += headers.map { |h| row[h] }.join(",") + "\n"
    end

    csv
  end

  private

  def calculate_workload_score(active_tasks)
    base_score = active_tasks.count * 10
    overdue_penalty = active_tasks.where("due_date < ?", Date.current).count * 25
    critical_penalty = active_tasks.where(priority: "critical").count * 15

    [base_score + overdue_penalty + critical_penalty, 100].min
  end
end
