# frozen_string_literal: true
class Integrations::SaasDiscoveryConnector
  DISCOVERY_SERVICE_API = {
    send_app_context: {
      content_type: 'application/json',
      http_method: 'post',
      url: '/api/v2/application/registration'
    }
  }

  def send_app_context(body = {})
    get_discovery_service_response(:send_app_context, {body: body, headers: {'flint-secret-key': ORCHESTRATOR_CONFIG[:token]}})
  end

  private

  def get_discovery_service_response(api_call = nil, custom_params = {})
    begin
      params = construct_params(api_call, custom_params)
      HttpRequestProxy.new.fetch_using_req_params(params, {})
    rescue => error
      Rails.logger.error "Error while communicating Discovery Service. #{error.message} - #{error.backtrace.first}"
      raise error
    end
  end

  def construct_params(api_call, custom_params)
    rest_url = DISCOVERY_SERVICE_API[api_call][:url] % custom_params
    params = {
      domain: ORCHESTRATOR_CONFIG[:api_domain],
      ssl_enabled: true,
      content_type: DISCOVERY_SERVICE_API[api_call][:content_type],
      method: DISCOVERY_SERVICE_API[api_call][:http_method],
      rest_url: rest_url
    }
    params.merge!(custom_auth_header: custom_params[:headers]) if custom_params.key?(:headers)
    params.merge!(body: custom_params[:body].to_json) if custom_params.key?(:body)
    params
  end
end
