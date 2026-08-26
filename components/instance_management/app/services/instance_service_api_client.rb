# frozen_string_literal: true
module InstanceServiceApiClient
  class << self
    def invoke_api_request(service, request_params, path_key, path_params = nil)
      endpoint_config = SANDBOX_SDK_CONFIG[:endpoints][path_key]
      raise 'SDK endpoint not found' if endpoint_config.nil?

      endpoint = format_endpoint(endpoint_config[:path], path_params)
      request_params.merge!(context_params) { |_, old_val, _| old_val }

      if service.name == 'workflow_service'
        handle_workflow_service_request(service, endpoint, request_params)
      elsif service.name == 'Journey'
        handle_journey_request(service, endpoint, request_params)
      else
        handle_other_service_request(service, endpoint_config, endpoint, request_params)
      end
    rescue => e
      handle_api_request_error(e, service.host_url, path_key, endpoint_config, request_params)
    end

    def invoke_internal_request(request_params, path_key)
      endpoint_meta = SANDBOX_SDK_CONFIG[:endpoints][path_key.to_sym]
      return { code: 400, body: 'Invalid path key' } unless endpoint_meta

      request_params.merge!(context_params) { |_, old_val, _| old_val }

      begin
        controller_class = Object.const_get(endpoint_meta[:controller])
        controller = controller_class.new

        request = build_internal_request(endpoint_meta, request_params)
        response = ActionDispatch::Response.new

        controller.dispatch(endpoint_meta[:action], request, response)
        parse_response(response)
      rescue StandardError => e
        log_error(e, path_key, endpoint_meta, request_params)
        { code: 400, body: e.message }
      end
    end

    private

    def build_internal_request(endpoint_meta, request_params)
      ActionDispatch::Request.new(
        'REQUEST_METHOD' => endpoint_meta[:method].to_s.upcase,
        'CONTENT_TYPE'   => 'application/json',
        'rack.input' => StringIO.new(request_params.to_json),
        'action_dispatch.request.request_parameters' => request_params,
        'HTTP_INTERNAL_CALL' => 'true'
      )
    end

    def parse_response(response)
      Rails.logger.info("Response from Internal Request: #{response} :: #{response.body}")
      response_body = JSON.parse(response.body) rescue response.body
      Rails.logger.info("Parsed response :: #{response_body}")
      { code: response.code.to_i, body: response_body }
    end

    def log_error(exception, path_key, endpoint_meta, request_params)
      error_message = "Error invoking API request: #{path_key} :: #{endpoint_meta} :: #{request_params}"
      Rails.logger.error "#{error_message} :: #{exception.message} :: #{exception.backtrace.first(5).join("\n")}"
    end

    def api_headers(service)
      { 'X-sandbox-secret' => service.decrypted_primary_token, 'Content-Type' => 'application/json' }
    end

    def build_service_client(headers, method, url, params)
      Rails.logger.tagged('INSTANCE-SERVICE-API') { Rails.logger.info("method: #{method} :: url: #{url} :: payload: #{params}") }
      ServiceHelpers::ServiceClient.new(headers, params.to_json, method, url, :sandbox_sdk)
    end

    def handle_api_request_error(exception, host_url, path_key, endpoint_config, params)
      error_message = build_error_message(exception, host_url, path_key, endpoint_config, params)
      NewRelic::Agent.notice_error(exception, { error_desc: error_message })
      Rails.logger.error "#{error_message} :: #{exception.message} :: #{exception.backtrace}"
      { code: 400, body: exception.message }
    end

    def build_url(service, endpoint)
      if service.host_url.starts_with?('http')
        "#{service.host_url}#{endpoint}"
      else
        "#{protocol}://#{service.host_url}#{endpoint}"
      end
    end

    def protocol
      (Rails.env.development? || Rails.env.test?) ? 'http' : 'https'
    end

    def format_endpoint(path, path_params)
      path_params ? format(path, path_params) : path
    end

    def build_error_message(exception, host_url, path_key, endpoint_config, params)
      if endpoint_config.nil?
        "SDK endpoint not found for #{host_url} :: #{path_key} :: #{params}"
      else
        "Error making api request to #{host_url} :: #{endpoint_config[:method]} :: #{endpoint_config[:path]} :: #{params}"
      end
    end

    def context_params
      {
        account_id: Account.current.id,
        user_id: User.current&.id,
        workspace_id: (Workspace.current || Account.current.global_workspace_from_cache).display_id
      }
    end

    def handle_workflow_service_request(service, endpoint, request_params)
      url = build_url(service, endpoint)
      Rails.logger.tagged('SANDBOX-SDK-API-REQUEST') { Rails.logger.info("method: post :: url: #{url} :: payload: #{request_params}") }
      response = WorkflowService::Proxy.new(url: url, request_method: :post, body: request_params).call
      Rails.logger.info("Code: #{response.status} :: Response: #{response.body.inspect[0..500]}") # log only first 500 chars
      { code: response.status, body: response.body }
    end

    def handle_journey_request(service, endpoint, request_params)
      url = build_url(service, endpoint)
      Rails.logger.tagged('SANDBOX-SDK-API-REQUEST') { Rails.logger.info("method: post :: url: #{url} :: payload: #{request_params}") }
      response = JourneyService::Utils.sandbox_journey_response(url, request_params)
      Rails.logger.info("Response: #{response.inspect[0..500]}") # log only first 500 chars
      if response.is_a?(Hash) && response['error_type'].present?
        { code: response['error_type'], body: response }
      else
        { code: 200, body: response }
      end
    end

    def handle_other_service_request(service, endpoint_config, endpoint, request_params)
      client = build_service_client(api_headers(service), endpoint_config[:method], build_url(service, endpoint), request_params)
      client.make_request
      client.parsed_response
    end
  end
end
