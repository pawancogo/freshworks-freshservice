# frozen_string_literal: true

class ApprovalServiceProxy < HttpBaseProxy
  def initialize(request_method:, endpoint:, custom_headers: {}, body: nil, params: nil, handler_type:, api_type: :public)
    @request_method = request_method
    @handler_type = handler_type
    @api_type = api_type
    @url = construct_url(endpoint)
    @headers = approval_service_headers(custom_headers)
    @params = params
    @body = body
  end

  private

  FS_APPROVALS_SERVICE_URL = '%{base_url}%{port_no}%{endpoint}'
  private_constant :FS_APPROVALS_SERVICE_URL

  def construct_url(endpoint)
    format(FS_APPROVALS_SERVICE_URL, { base_url: APPROVALS_SERVICE_CONFIG[:channel_endpoint_host], port_no: port_no, endpoint: endpoint })
  end

  # :nocov:
  def port_no
    ':6069' if Rails.env.development?
  end
  # :nocov:

  def approval_service_headers(custom_headers)
    jwt_token = JWT.encode({ iss: get_issuer, exp: Time.now.to_i + 2.minutes }, AuthHelper.get_service_secret(:approvals_service), 'HS256')
    base_headers = {}.tap do |header|
      header['Content-Type'] = 'application/json'
      header['Authorization'] = "#{auth_type} #{jwt_token}"
      header['run-as-user'] = User.current.id if User.current
      header['X-FW-ORIGINAL-DOMAIN'] = Account.current.full_domain if Account.current
    end
    base_headers.merge!(custom_headers)
  end

  def get_issuer
    (@api_type == :public) ? 'approvals_service' : 'freshservice_channel_apis'
  end

  def auth_type
    (@api_type == :public) ? 'Token' : 'Bearer'
  end
end
