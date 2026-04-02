class ProjectsController < ApplicationController
  # BUG: No authentication — no before_action :authenticate_user!

  def index
    @projects = Project.all

    # BUG: N+1 query — iterating projects and calling tasks.count per project
    projects_data = @projects.map do |project|
      {
        id: project.id,
        name: project.name,
        description: project.description,
        status: project.status,
        owner: project.user.name,
        task_count: project.tasks.count,
        completed_tasks: project.tasks.where(status: "done").count,
        completion: project.completion_percentage,
        created_at: project.created_at
      }
    end

    render json: { projects: projects_data }
  end

  def show
    @project = Project.find(params[:id])
    render json: {
      project: @project.as_json(include: { tasks: { include: :assignee } })
    }
  end

  def create
    # BUG: No strong parameters — permits everything
    @project = Project.new(params.permit!)

    # BUG: Fat controller — validation, creation, notification, analytics all inline
    if @project.name.blank?
      render json: { error: "Name is required" }, status: :bad_request
      return
    end

    if @project.name.length > 255
      render json: { error: "Name too long" }, status: :bad_request
      return
    end

    # Manual slug generation instead of using a gem or concern
    @project.name = @project.name.strip
    slug = @project.name.downcase.gsub(/[^a-z0-9]+/, "-").gsub(/^-|-$/, "")

    if Project.exists?(name: @project.name)
      render json: { error: "Project name already taken" }, status: :conflict
      return
    end

    if @project.save
      # Inline notification logic that should be in a service/job
      begin
        notify_team_members(@project)
      rescue => e
        Rails.logger.error "Failed to notify: #{e.message}"
      end

      # Inline analytics tracking
      track_project_creation(@project)

      render json: { project: @project }, status: :created
    else
      render json: { errors: @project.errors.full_messages }, status: :unprocessable_entity
    end
  end

  def update
    @project = Project.find(params[:id])

    if @project.update(params.permit!)
      render json: { project: @project }
    else
      render json: { errors: @project.errors.full_messages }, status: :unprocessable_entity
    end
  end

  def destroy
    @project = Project.find(params[:id])
    @project.destroy

    render json: { message: "Project deleted" }
  end

  def archive
    @project = Project.find(params[:id])
    @project.update!(status: "archived")

    render json: { project: @project }
  end

  def stats
    @projects = Project.all

    # More N+1 queries in statistics
    stats = {
      total: @projects.count,
      active: @projects.where(status: "active").count,
      archived: @projects.where(status: "archived").count,
      with_overdue_tasks: @projects.select { |p| p.tasks.any?(&:overdue?) }.count,
      average_tasks: @projects.map { |p| p.tasks.count }.sum.to_f / [@projects.count, 1].max
    }

    render json: { stats: stats }
  end

  private

  def notify_team_members(project)
    User.where(role: :member).each do |user|
      Rails.logger.info "Notifying #{user.email} about new project: #{project.name}"
      # In a real app, this would send emails synchronously in the request cycle
      # which is another performance antipattern
    end
  end

  def track_project_creation(project)
    Rails.logger.info "ANALYTICS: project_created id=#{project.id} name=#{project.name} user=#{project.user_id}"
  end
end
