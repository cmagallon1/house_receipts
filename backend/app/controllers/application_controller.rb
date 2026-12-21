class ApplicationController < ActionController::API
  include ActionController::Cookies
  include Authentication
  include Pagy::Method

  before_action :require_json, unless: -> { request.get? || request.head? }

  before_action :reject_null_bytes

  rescue_from ActiveRecord::RecordNotFound do |e|
    render json: { errors: { base: [ "#{e.model || 'Record'} not found" ] } }, status: :not_found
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

  def reject_null_bytes
    return unless null_bytes?(params.to_unsafe_h)

    render json: { errors: { base: [ "Request contains invalid characters" ] } }, status: :bad_request
  end

  def null_bytes?(value)
    case value
    when String then value.include?("\u0000")
    when Array then value.any? { null_bytes?(it) }
    when Hash then value.any? { |k, v| null_bytes?(k) || null_bytes?(v) }
    else false
    end
  end

  def require_json
    head :unsupported_media_type unless request.media_type == "application/json"
  end
end
