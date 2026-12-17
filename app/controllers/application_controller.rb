class ApplicationController < ActionController::API
  include ActionController::Cookies
  include Authentication
  include Pagy::Method

  before_action :require_json, unless: -> { request.get? || request.head? }

  rescue_from ActiveRecord::RecordNotFound do |_e|
    render json: { errors: { base: [ "Record not found" ] } }, status: :not_found
  end

  rescue_from ActionController::ParameterMissing do |e|
    render json: { errors: { base: [ e.message ] } }, status: :bad_request
  end

  rescue_from ActiveRecord::RecordInvalid do |e|
    render json: { errors: e.record.errors.messages }, status: :unprocessable_content
  end

  rescue_from ActiveRecord::RecordNotDestroyed do |e|
    render json: { errors: e.record.errors.messages }, status: :unprocessable_content
  end

  private

  def require_json
    head :unsupported_media_type unless request.media_type == "application/json"
  end
end
