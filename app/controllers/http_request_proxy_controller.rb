# frozen_string_literal: true
class HttpRequestProxyController < ApplicationController
  include Integrations::AppsUtil
  include Redis::IntegrationsRedis
  include Integrations::WorkflowMax::Api
  include CredentialStoreHelper
  include Integrations::ApiRequestTypes
  include Integrations::OauthHelper

  
  skip_before_action :check_privilege, :verify_authenticity_token
  before_action :authenticated_agent_check
  before_action :populate_server_password
  before_action :populate_additional_headers
  before_action :verify_domain
  before_action :check_manage_dispatch_rules_privilege, only: [:fetch], if: -> { params.key?('credential_id') }
  before_action :validate_request_params, :substitute_request_details, only: [:fetch], if: -> { modern_ui? }

  DOMAIN_WHITELIST = "INTEGRATION_WHITELISTED_DOMAINS"

  def fetch
    http_request_proxy = params["test_workflow_webhook"] ? HttpRequestProxyForWf.new : HttpRequestProxy.new
    fetch_credentials(params) if params["check_status_code"] && params.key?('credential_id') && params['credential_id'].present?
    http_resp = http_request_proxy.fetch(params, request)
    response.headers.merge!(http_resp.delete('x-headers')) if http_resp['x-headers'].present?
    render_response(http_resp)
  end

  def render_response(http_resp)
    unless private_api?
      # In Rails 5, render :text is deprecated, so replacing the text value with :plain in html rendering alone
      http_resp[:plain] = http_resp.delete(:text) if http_resp.present?
      return render http_resp
    end
    @json_response = http_resp.to_json
    render '/json_response', status: 200
  end

  private
    def populate_server_password  
      if params[:use_server_password].present?
       installed_app = current_account.installed_apps_from_cache[params[:app_name].to_sym]
        if params[:app_name] == "surveymonkey" and params[:domain]=='api.surveymonkey.net'
          render :status => :unauthorized and return unless current_user.privilege?(:admin_tasks)
          params[:custom_auth_header] = {"Authorization" => "Bearer #{installed_app.configs[:inputs]['oauth_token']}"}
        elsif params[:app_name] == "harvest"
          harvest_auth(installed_app)
        elsif params[:app_name] == "pivotal_tracker"
          params[:custom_auth_header] = {"X-Trackertoken" => "#{installed_app.configs[:inputs]['api_key']}" }
          params[:domain] = 'www.pivotaltracker.com'
        elsif params[:app_name] == "sugarcrm"
          @domain_verified = true
          params[:body] = params[:body] % { :SESSION_ID => installed_app.configs[:inputs]['session_id'] } 
        elsif params[:app_name] == "bomgar"
          params[:password] = installed_app.configsdecrypt_password
          @domain_verified = true
        elsif params[:app_name] == "jira"
          params[:password] = installed_app.configsdecrypt_password
          # when we concatenate html_safe? string with non html_safe? string, the latter is escaped.
          # As we don't want the url's to be escaped, we unescape the domain
          params[:domain] = CGI.unescapeHTML(installed_app.configs[:inputs][:domain])
          params[:username] = installed_app.configs[:inputs][:username]
          @domain_verified = true
        elsif params[:app_name] == 'workflow_max'.freeze
          validate_and_reset_oauth_token(installed_app)
          build_request_for_workflow_max(installed_app)
        elsif params[:app_name] == 'salesforce'.freeze
          populate_auth_header(installed_app)
        else
          params[:password] = installed_app.configsdecrypt_password
        end
      end
    end

    def populate_auth_header(installed_app)
      oauth_token = refresh_and_store_access_token(installed_app) || installed_app.configs[:inputs]['oauth_token']
      params[:custom_auth_header] = { "Authorization" => "OAuth #{oauth_token}" }
    end

    def harvest_auth(installed_app)
      params[:domain] = CGI.unescapeHTML(installed_app.configs[:inputs][:domain])
      user_credential = installed_app.user_credentials.find_by(user_id: current_user)
      return if user_credential.blank?
      params[:username] = user_credential.auth_info[:username]
      params[:password] = Base64.decode64(user_credential.auth_info[:password])
    end

    def authenticated_agent_check
      render :status => 401 if current_user.blank? || current_user.agent.blank?
    end

    def populate_additional_headers
      return if params["additional_custom_header"].nil?
      begin
        custom_headers = JSON.parse(params["additional_custom_header"]) 
      rescue Exception => e
        NewRelic::Agent.notice_error(e,{:custom_params => {:description => "Error setting custom headers"}}) 
      end
      unless custom_headers.nil?
        params[:custom_auth_header] = (params[:custom_auth_header] || {}).merge(custom_headers)
      end
    end

    def verify_domain
      return if @domain_verified ||  Rails.env.development? || params[:check_status_code]
      begin
        parsed_url = URI.parse(params[:domain])
        parsed_url = URI.parse("#{request.protocol}#{params[:domain]}") if parsed_url.scheme.nil?
        host = parsed_url.host
        host = "#{host}:#{parsed_url.port}" if [80, 443].exclude?(parsed_url.port)
        whitelisted = is_value_in_set?(DOMAIN_WHITELIST, host)
        unless whitelisted
          main_domain_regex = /^(?:(?>[a-z0-9-]*\.)+?|)([a-z0-9-]+\.(?>[a-z]*(?>\.[a-z]{2})?))$/i
          main_domain = parsed_url.host.gsub(main_domain_regex, '\1')
          main_domain = "#{main_domain}:#{parsed_url.port}" if [80, 443].exclude?(parsed_url.port)
          whitelisted = is_value_in_set?(DOMAIN_WHITELIST, main_domain)
        end

        unless whitelisted
          Rails.logger.error "4cfc55925b4585a66ad2265b90c97fd8ddb67b37WHITELIST #{parsed_url.host} is not in the whitelist for account id: #{current_account.id}"
          render :status => 404
        end
      rescue Exception => e
        NewRelic::Agent.notice_error(e,{:custom_params => {:account_id => current_account.id, :url => params[:domain] }})
        render :status => 404
      end
    end

    def modern_ui?
      !params[:legacy_ui] && params[:app_name].present? && APPS_MIGRATED_TO_INTERNAL_FETCH.include?(params[:app_name])
    end

    def validate_request_params
      head :unprocessable_entity and return unless params[:request_type] && params[:required_keys] && !params[:rest_url]

      request_types = REQUEST_TYPES[params[:app_name].to_sym]
      @required_request_details = request_types[params[:request_type].to_sym]
      head :bad_request and return unless @required_request_details && @required_request_details[:permitted_keys].sort == params[:required_keys].keys.sort
    end

    def substitute_request_details
      params[:http_request_proxy][:rest_url] = Liquid::Template.parse(@required_request_details[:rest_url]).render(params[:required_keys].to_h)
      params[:http_request_proxy][:method] = @required_request_details[:method]
    end

    def check_manage_dispatch_rules_privilege
      # This check enforces manage_dispatch_rules privilege when credential_id is provided, matching the UI's Test Webhook flow logic.
      head :unauthorized unless current_user.privilege?(:manage_dispatch_rules)
    end
end
