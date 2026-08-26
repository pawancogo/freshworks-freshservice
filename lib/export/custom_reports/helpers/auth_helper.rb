# frozen_string_literal: true
module Export::CustomReports::Helpers
  class AuthHelper
    include Itil::AnalyticReports::AuthHelper
    private_class_method :new
    def self.instance
      Thread.current['auth_helper'] = new if Thread.current['auth_helper'].nil?
      Thread.current['auth_helper']
    end

    def fetch_auth_token(is_force_fetch)
      return @auth_token if @auth_token.present? && !is_force_fetch && !token_expired?
      @sys_usr = Account.current.system_user_from_cache
      url = "#{FRESHVISUALS_CONFIG['base_url']}/login"
      token = user_authorization_token(@sys_usr).to_s
      payload = {auth: token, appName: 'freshservice'}.to_json
      headers = { 'Content-Type': 'application/json' }
      response = ServiceHelpers::ServiceClient.new(headers, payload, :post, url, :freshvisuals).make_request
      raise RequestFailedError.new(response) unless response.code == 200
      @auth_token = JSON.parse(response)['response']['authToken']
      compute_next_expiry_time
      @auth_token
    end

    def current_portal
      @current_portal ||= Portal.current || Account.current.main_portal_from_cache
    end

    def fetch_portal_full_url(portal)
      protocol = portal.ssl_enabled? ? 'https://' : 'http://'
      port = (Rails.env.development? ? ':3000' : '')
      protocol + portal.host + port
    end

    def self.clear_thread_instance
      Thread.current['auth_helper'] = nil
    end

    private

    def initialize
      @account_id = Account.current.id
      @auth_token = nil
      @expiry_time = 0
    end

    def token_expired?
      Time.zone.now > @expiry_time
    end

    def compute_next_expiry_time
      begin
        decoded_auth_token = JWT.decode(@auth_token, WorkspaceStrategies::Helpers::Analytics.fetch('client_secret'), false, { algorithm: 'HS256' })[0]
        @expiry_time = Time.zone.at(decoded_auth_token['sessionExpiresAt'])
      rescue
        Rails.logger.error("An error occurred in parsing expiry time: #{ @expiry_time } ")
        @expiry_time = 0
      end
    end
  end
end
