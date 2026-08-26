# frozen_string_literal: true

module DevopsPlatform
  class ProxyService
    attr_reader :options

    def initialize(args, endpoint, method, options = {})
      @params = args
      @endpoint = endpoint
      @method = method
      @options = options
    end

    def perform
      ServiceHelpers::ServiceClient.new(headers, @params.to_json, @method, "#{DEVOPS_PLATFORM_CONFIG[:endpoint]}#{@endpoint}", :devops_platform).make_request
    rescue => err
      NewRelic::Agent.notice_error(err, { error_desc: "Error occured on devops_platform call for account id - #{current_account_id}" })
      Rails.logger.tagged("DEVOPS-PLATFORM-ERROR") { Rails.logger.error "Error on devops_platform call for account_id: #{current_account_id} -> error: #{err.message} backtrace -> #{err.backtrace.join("\n")} " }
      raise err
    end

    private

    def headers
      {
        'Content-Type' => 'application/json',
        'X-Request-Id' => Thread.current[:message_uuid],
        'X-Forwarded-For' => Thread.current[:client_ip],
        'Authorization' => "Bearer #{generate_jwt_auth_token}",
        'X-FW-ORIGINAL-DOMAIN' => current_account_domain
      }
    end

    def generate_jwt_auth_token
      payload = {
        iss: AppConfig['app_name'].downcase,
        iat: Time.now.to_i,
        exp: (Time.now.to_i + AuthHelper.token_expiry_time),
        account_domain: current_account_domain,
        account_id: current_account_id,
        user_id: User.current&.id
      }
      payload[:original_user_id] = Current.original_user if Current.original_user.present?
      JWT.encode(payload, AuthHelper.devops_secret)
    end

    def current_account_id
      return @_current_account_id if defined?(@_current_account_id)
      @_current_account_id = Account.current.try(:id) || options[:account_id]
    end

    def current_account_domain
      return @_current_account_domain if defined?(@_current_account_domain)
      @_current_account_domain = Account.current.try(:full_domain) || options[:account_domain]
    end
  end
end
