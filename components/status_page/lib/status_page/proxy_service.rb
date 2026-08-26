# frozen_string_literal: true

module StatusPage
  class ProxyService
    def initialize(args, endpoint, method, options = {})
      @params = args
      @endpoint = endpoint
      @method = method
      @options = options
    end

    def perform
      ServiceHelpers::ServiceClient.new(headers, @params.to_json, @method, "#{STATUS_PAGE_CONFIG[:endpoint]}#{@endpoint}", :status_page).make_request
    end

    private

    def headers
      {
        'Content-Type' => 'application/json',
        'X-Request-Id' => Thread.current[:message_uuid],
        'X-Forwarded-For' => Thread.current[:client_ip],
        'Authorization' => "Bearer #{JwtHelper.generate_jwt(secret: secret)}"
      }.tap do |hash|
        hash['Host'] = @options[:host] if @options[:host]
        hash['run-as-user'] = @options[:run_as_user] if @options[:run_as_user]
        hash['X-Status-Page-Account-Id'] = @options[:sp_account_id] if @options[:sp_account_id]
        hash['X-API-Type'] = api_type
      end
    end

    def secret
      AuthHelper.get_service_secret(:status_page)
    end

    def api_type
      @options[:api_type].presence || (Current.private_api? ? 'private' : 'v2')
    end
  end
end
