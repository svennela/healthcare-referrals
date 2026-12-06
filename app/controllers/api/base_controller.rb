class Api::BaseController < ApplicationController
  INDEX_LIMIT = 100

  rescue_from ActiveRecord::RecordNotFound, with: :render_not_found
  rescue_from ActiveRecord::RecordInvalid, with: :render_unprocessable_entity
  rescue_from ActiveRecord::RecordNotUnique, with: :render_conflict
  rescue_from ActionController::ParameterMissing, with: :render_bad_request
  rescue_from ActionDispatch::Http::Parameters::ParseError, with: :render_invalid_json

  private

  def render_not_found(_exception)
    render json: error_body("not_found", "Resource not found"), status: :not_found
  end

  def render_unprocessable_entity(exception)
    details = exception.record.errors.map do |error|
      { field: error.attribute.to_s, message: error.message }
    end

    render json: error_body("unprocessable_entity", "Validation failed", details), status: :unprocessable_content
  end

  def render_conflict(_exception)
    render json: error_body("conflict", "A record with that identifier already exists"), status: :conflict
  end

  def render_bad_request(exception)
    render json: error_body("bad_request", exception.message), status: :bad_request
  end

  def render_invalid_json(_exception)
    render json: error_body("bad_request", "Invalid JSON payload"), status: :bad_request
  end

  def error_body(code, message, details = nil)
    error = { code: code, message: message }
    error[:details] = details if details.present?
    { error: error }
  end
end
