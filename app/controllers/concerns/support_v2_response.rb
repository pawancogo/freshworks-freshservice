# frozen_string_literal: true

module SupportV2Response
  extend ActiveSupport::Concern

  included do
    rescue_from StandardError, with: :internal_server_error
    rescue_from ActiveRecord::RecordNotFound, with: :record_not_found
    rescue_from DomainNotReady, with: :domain_not_found
  end

  # Backend error, translation not required
  ERROR_CODES = [
    [500, :internal_server_error, 'Something went wrong. Please try again later.'],
    [404, :not_found, 'Record Not Found'],
    [403, :forbidden, 'You do not have access to perform this action'],
    [401, :unauthorized, 'Unauthorized'],
  ]

  ERROR_MESSAGE = Hash[ERROR_CODES.map { |i| [i[1], i[2]] }]
  ERROR_CODE = Hash[ERROR_CODES.map { |i| [i[1], i[0]] }]

  private

  # 500
  def internal_server_error(exception)
    NewRelic::Agent.notice_error(exception, account_id: current_account.id)
    Rails.logger.info(exception.to_s)
    Rails.logger.error(exception.backtrace)
    error_response(status: :internal_server_error)
  end

  # 422
  def unprocessable_entity(message: nil)
    message ||= ERROR_MESSAGE[:unprocessable_entity]
    render_response(payload: { error: message }, status: :unprocessable_entity)
  end

  # 404
  def record_not_found
    error_response(status: :not_found)
  end

  def domain_not_found
    respond_to do |format|
      format.html { render '/errors/invalid_domain', status: :not_found, layout: false }
      format.json { error_response(status: :not_found) }
    end
  end

  # 403
  def forbidden(message: nil)
    message ||= ERROR_MESSAGE[:forbidden]
    render_response(payload: { error: message }, status: :forbidden)
  end

  # 401
  def unauthorized(message: nil)
    message ||= ERROR_MESSAGE[:unauthorized]
    render_response(payload: { error: message }, status: :unauthorized)
  end

  def error_response(message: nil, status: )
    respond_to do |format|
      format.html do
        render file: "#{Rails.root}/public/#{ERROR_CODE[status]}.html",
               status: status,
               layout: false
      end
      format.json do
        render json: { error: message || ERROR_MESSAGE[status] },
               status: status
      end
    end
  end
end
