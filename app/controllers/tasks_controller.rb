class TasksController < ApplicationController
  before_action :set_project, only: [:index, :create]

  def index
    # BUG: Performance — unbounded query with no limit or pagination
    @tasks = Task.where(project_id: @project.id)

    render json: {
      tasks: @tasks.as_json(include: :assignee)
    }
  end

  def show
    @task = Task.find(params[:id])

    render json: {
      task: @task.as_json(include: [:assignee, :project])
    }
  end

  def create
    @task = @project.tasks.new(task_params)

    # BUG: Business logic in controller — priority calculation
    if @task.due_date.present? && @task.due_date < 2.days.from_now
      @task.priority = "critical"
    elsif @task.due_date.present? && @task.due_date < 1.week.from_now
      @task.priority = "high"
    end

    # BUG: More business logic — assignment validation
    if params[:assignee_id].present?
      assignee = User.find_by(id: params[:assignee_id])
      if assignee.nil?
        render json: { error: "Assignee not found" }, status: :not_found
        return
      end

      # Check how many tasks the assignee already has
      active_task_count = Task.where(assignee_id: assignee.id)
                              .where.not(status: "done")
                              .count

      if active_task_count > 10
        render json: { error: "Assignee has too many active tasks" }, status: :unprocessable_entity
        return
      end

      @task.assignee = assignee
    end

    # BUG: Deadline validation logic in controller
    if @task.due_date.present? && @task.due_date < Date.current
      render json: { error: "Due date cannot be in the past" }, status: :unprocessable_entity
      return
    end

    if @task.save
      render json: { task: @task }, status: :created
    else
      render json: { errors: @task.errors.full_messages }, status: :unprocessable_entity
    end
  end

  def update
    # BUG: IDOR — finds task by ID without scoping to current user or project ownership
    @task = Task.find(params[:id])

    if @task.update(task_params)
      render json: { task: @task }
    else
      render json: { errors: @task.errors.full_messages }, status: :unprocessable_entity
    end
  end

  def destroy
    # BUG: IDOR — same issue, anyone can delete any task
    @task = Task.find(params[:id])
    @task.destroy

    # BUG: Inconsistent response — render nothing vs JSON in other actions
    head :no_content
  end

  def bulk_update
    # BUG: No authentication, no ownership check, permits everything
    task_ids = params[:task_ids] || []
    status = params[:status]

    Task.where(id: task_ids).update_all(status: status, updated_at: Time.current)

    # BUG: Inconsistent response format
    render json: { updated: task_ids.length }
  end

  def assign
    @task = Task.find(params[:id])
    @task.update!(assignee_id: params[:assignee_id])

    render json: { task: @task.as_json(include: :assignee) }
  end

  def search
    # BUG: Unbounded search with no pagination
    query = params[:q]
    @tasks = Task.where("title ILIKE ? OR description ILIKE ?", "%#{query}%", "%#{query}%")

    render json: { tasks: @tasks }
  end

  private

  def set_project
    @project = Project.find(params[:project_id])
  end

  def task_params
    params.require(:task).permit(:title, :description, :status, :priority, :due_date, :estimated_hours)
  end
end
