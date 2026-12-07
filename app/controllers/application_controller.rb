class ApplicationController < ActionController::API
  include ActionController::Cookies
  include Authentication

  before_action :require_json, unless: -> { request.get? || request.head? }

  private

  def require_json
    head :unsupported_media_type unless request.media_type == "application/json"
  end
end
