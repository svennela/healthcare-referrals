class ErrorsController < ApplicationController
  def show
    status = status_from_path
    render json: {
      error: {
        code: code_for(status),
        message: Rack::Utils::HTTP_STATUS_CODES.fetch(status)
      }
    }, status: status
  end

  private

  def status_from_path
    match = request.env["PATH_INFO"].to_s[/\A\/(\d{3})\z/, 1]
    status = match.to_i
    Rack::Utils::HTTP_STATUS_CODES.key?(status) ? status : 500
  end

  def code_for(status)
    Rack::Utils::HTTP_STATUS_CODES.fetch(status).downcase.tr(" ", "_")
  end
end
