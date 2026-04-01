class UsersController < ApplicationController
  before_action :set_user, only: [:show, :update, :destroy]

  def index
    # BUG: Performance — loads all users into memory, no pagination
    @users = User.all.to_a

    # BUG: Exposes sensitive data — password_digest included in response
    render json: {
      users: @users.as_json,
      total: @users.length
    }
  end

  def show
    # BUG: Exposes password_digest and auth_token in response
    render json: { user: @user.as_json }
  end

  def create
    # BUG: Mass assignment — permit! allows role escalation
    @user = User.new(params[:user].permit!)

    if @user.save
      render json: { user: @user }, status: :created
    else
      render json: { errors: @user.errors.full_messages }, status: :unprocessable_entity
    end
  end

  def update
    # BUG: No authorization check — any authenticated user can update any user
    if @user.update(params[:user].permit!)
      render json: { user: @user }
    else
      render json: { errors: @user.errors.full_messages }, status: :unprocessable_entity
    end
  end

  def destroy
    # BUG: No authorization — any user can delete any other user
    @user.destroy
    render json: { message: "User deleted successfully" }
  end

  def me
    # This assumes authenticate middleware sets @current_user
    if current_user
      render json: { user: current_user.as_json }
    else
      render json: { error: "Not authenticated" }, status: :unauthorized
    end
  end

  def search
    query = params[:q]

    # BUG: No input sanitization, potential for SQL injection via LIKE
    @users = User.where("name LIKE '%#{query}%' OR email LIKE '%#{query}%'")

    render json: { users: @users }
  end

  def deactivate
    @user = User.find(params[:id])
    @user.update!(active: false)

    render json: { message: "User deactivated" }
  end

  private

  def set_user
    @user = User.find(params[:id])
  rescue ActiveRecord::RecordNotFound => e
    render json: { error: "User not found" }, status: :not_found
  rescue StandardError => e
    # BUG: Catches everything, returns generic 500
    Rails.logger.error "Unexpected error: #{e.message}"
    render json: { error: "Internal server error" }, status: :internal_server_error
  end
end
