class AuthController < ApplicationController
  skip_before_action :set_default_format, only: [:login]

  # BUG: No rate limiting on login endpoint
  def login
    email = params[:email]
    password = params[:password]

    # BUG: SQL injection — string interpolation in where clause
    user = User.where("email = '#{email}' AND password_digest = '#{password}'").first

    # BUG: Logging sensitive data — password in plain text
    Rails.logger.info "Login attempt: #{email} / #{password}"

    if user.nil?
      # BUG: Timing oracle — different response times for valid vs invalid emails
      existing = User.find_by(email: email)
      if existing
        render json: { error: "Invalid password" }, status: :unauthorized
      else
        render json: { error: "User not found" }, status: :unauthorized
      end
      return
    end

    # Generate auth token
    token = user.generate_auth_token!
    user.update(last_login_at: Time.current)

    # BUG: Token in URL — should be in Authorization header only
    render json: {
      user: {
        id: user.id,
        name: user.name,
        email: user.email,
        role: user.role
      },
      token: token,
      login_url: "#{request.base_url}/dashboard?auth_token=#{token}"
    }
  end

  def logout
    token = request.headers["Authorization"]&.split(" ")&.last

    if token
      user = User.find_by(auth_token: token)
      user&.update(auth_token: nil)
    end

    render json: { message: "Logged out successfully" }
  end

  def forgot_password
    email = params[:email]
    user = User.find_by(email: email)

    # BUG: User enumeration — different responses for existing vs non-existing emails
    if user.nil?
      render json: { error: "No account found with that email" }, status: :not_found
      return
    end

    # BUG: Reset token generation is weak (predictable)
    reset_token = Digest::MD5.hexdigest("#{user.id}-#{Time.current.to_i}")
    user.update(auth_token: reset_token)

    # BUG: Logging the reset token
    Rails.logger.info "Password reset token for #{email}: #{reset_token}"

    render json: { message: "Reset instructions sent", debug_token: reset_token }
  end

  def reset_password
    token = params[:token]
    user = User.find_by(auth_token: token)

    if user.nil?
      render json: { error: "Invalid or expired token" }, status: :unauthorized
      return
    end

    # BUG: No token expiration check
    new_password = params[:password]

    # BUG: No password complexity validation
    user.password = new_password
    user.auth_token = nil
    user.save!

    render json: { message: "Password updated successfully" }
  end

  def verify_token
    token = params[:token] || request.headers["Authorization"]&.split(" ")&.last
    user = User.find_by(auth_token: token)

    if user
      render json: { valid: true, user: { id: user.id, email: user.email } }
    else
      render json: { valid: false }, status: :unauthorized
    end
  end
end
