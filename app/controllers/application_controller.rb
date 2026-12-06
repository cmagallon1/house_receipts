class ApplicationController < ActionController::API
  before_action :require_authentication
  before_action :require_json, unless: -> { request.get? || request.head? }

  def self.allow_unauthenticated_access(**options)
    skip_before_action :require_authentication, **options
  end

  private

  def require_json
    head :unsupported_media_type unless request.media_type == "application/json"
  end

  def require_authentication
    render json: { errors: "Not authenticated" }, status: :unauthorized unless authenticated?
  end

  def authenticated?
    current_user.present?
  end

  def current_user
    @current_user ||= User.find_by(id: session[:user_id])
  end
end
