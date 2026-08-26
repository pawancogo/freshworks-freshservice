# frozen_string_literal: true

module TaskService
  class Proxy < HttpBaseProxy
    attr_reader :url

    def initialize(request_method:, url:, body: nil, params: {}, jwt_context: :service)
      @body = body
      @url = url
      @params = params
      @request_method = request_method
      @jwt_context = jwt_context
    end

    def call
      log_request
      response = super
      log_response(response)
      response
    end

    # Uses configured channel_endpoint_host from task_service.yml for server-initiated API calls
    # @param endpoint [String] API endpoint path (e.g., 'task-management/ws/2/checklist-template-mappings')
    # @param body [Hash] Request body (optional)
    # @param params [Hash] Query parameters (optional)
    # @param request_method [Symbol] HTTP method (:get, :post, :put, :delete, etc.)
    # @param jwt_context [Symbol] :iam or :service (default :service)
    # @return [Faraday::Response] HTTP response
    def self.call_api(endpoint:, body: nil, params: {}, request_method: :get, jwt_context: :service)
      base_url = TASK_SERVICE_CONFIG[:host]
      url = "#{base_url}/api/channel/internal/#{endpoint}"

      proxy = new(
        request_method: request_method,
        url: url,
        body: body,
        params: params,
        jwt_context: jwt_context
      )
      proxy.call
    end

    private

    def headers
      header = {
        'Content-Type' => 'application/json',
        'Authorization' => "Bearer #{build_jwt}"
      }
      header['run-as-user'] = User.current.id if @jwt_context == :iam && User.current
      header['X-FW-ORIGINAL-DOMAIN'] = Account.current.full_domain if Account.current
      header
    end

    def build_jwt
      if @jwt_context == :iam && User.current && Account.current
        iam_jwt
      else
        service_jwt
      end
    end

    # IAM-style JWT with user, account, privileges (for request context e.g. call_checklist_template_mappings from controller).
    def iam_jwt
      authenticator = Channel::Iam::TaskServiceAuthenticator.new(@url, @request_method)
      authenticator.send(:build_iam_jwt)
    end

    # Service-to-service JWT with iss + exp and account context (for background/consumer e.g. checklist template mappings sync from Karafka).
    def service_jwt
      payload = service_jwt_base_payload
      payload.merge!(service_jwt_account_claims) if Account.current
      JWT.encode(payload, AuthHelper.get_service_secret(:'task_service'), 'HS256')
    end

    def service_jwt_base_payload
      {
        iss: 'freshservice_channel_apis',
        exp: Time.now.to_i + 2.minutes,
        product: 'freshservice'
      }
    end

    def service_jwt_account_claims
      acct = Account.current
      {
        account_id: acct.id.to_s,
        freshid_account_id: acct.freshid_account_id.to_s,
        name: acct.name,
        account_domain: acct.full_domain,
        org_uid: acct.organisation.org_uid,
        org_id: acct.organisation.id
      }
    end

    def handler_type
      :task_service
    end

    def log_request
      Rails.logger.info "#{Thread.current[:message_uuid]} TaskService Request: payload: #{@body.to_json}, url: #{@url}, method: #{@request_method}"
    end

    def log_response(response)
      Rails.logger.info "#{Thread.current[:message_uuid]} TaskService Response: #{response.body}, status: #{response.status}"
    end
  end
end
