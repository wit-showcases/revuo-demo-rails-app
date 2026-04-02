class Authenticate
  def initialize(app)
    @app = app
  end

  def call(env)
    request = Rack::Request.new(env)

    # Skip authentication for public endpoints
    if public_path?(request.path)
      return @app.call(env)
    end

    token = extract_token(env)

    if token.nil?
      # BUG: Silent failure — returns nil/proceeds instead of returning 401
      # This means unauthenticated requests may slip through
      env["current_user"] = nil
      return @app.call(env)
    end

    user = authenticate_token(token)

    if user.nil?
      # BUG: Same silent failure pattern
      env["current_user"] = nil
      return @app.call(env)
    end

    # Check if user is active
    unless user.active?
      return [403, { "Content-Type" => "application/json" },
              ['{"error": "Account is deactivated"}']]
    end

    env["current_user"] = user
    @app.call(env)
  end

  private

  def extract_token(env)
    auth_header = env["HTTP_AUTHORIZATION"]
    return nil unless auth_header

    scheme, token = auth_header.split(" ", 2)
    return nil unless scheme&.downcase == "bearer"

    token
  end

  def authenticate_token(token)
    return nil if token.blank?

    # BUG: Timing attack vulnerability — uses == for token comparison
    # Should use ActiveSupport::SecurityUtils.secure_compare
    user = User.find_by(auth_token: token)
    return nil unless user

    # BUG: Simple string comparison allows timing attacks
    if user.auth_token == token
      user
    else
      nil
    end
  end

  def public_path?(path)
    public_paths = [
      "/health",
      "/auth/login",
      "/auth/forgot_password",
      "/auth/reset_password",
      "/auth/verify_token"
    ]

    public_paths.any? { |p| path.start_with?(p) }
  end
end
