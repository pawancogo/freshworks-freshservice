# frozen_string_literal: true

module Ams
  class ProxyService
    include Constants

    def initialize(args, endpoint, meth, options = {})
      @params = args
      @endpoint = endpoint
      @method = meth
      @config = options[:ams_config]&.symbolize_keys
      @fs_account_id = options[:account_id]
      @workspace_id = options[:workspace_id]
      @accessible_workspace_ids = options[:accessible_workspace_ids]
    end

    def perform
      ServiceHelpers::ServiceClient.new(header, @params.to_json, @method, "#{ALERT_MGMT_CONFIG['endpoint']}#{@endpoint}", :ams).make_request
    end

    private

    def ams_account_id
      ems_config[:ams_account_id]
    end

    def fs_account_id
      @fs_account_id ||= current_account.id
    end

    def workspace_id
      return if account_endpoint? # workspace_id is not required for account endpoints

      # we are using ternary operator to mock the calls as if its from primary workspace in case of old accounts or if esm is not enabled
      @workspace_id ||= current_workspace&.display_id
    end

    def header
      headers = {
        'x-fs-origin' => 'true',
        'Content-Type' => 'application/json',
        'X-Request-Id' => Thread.current[:message_uuid],
        'X-Forwarded-For' => Thread.current[:client_ip]
      }

      # workspace_id is required for integration and alert_rule crud operations (admin_modules),
      # and not required for account, alert & alert_note operations (transactional data)
      # because the ams alerts controller relies on the alert's workspace_id instead of the workspace_id in the header
      headers['X-ENV-WORKSPACE-ID'] = workspace_id if workspace_id

      headers.merge!(app_key_header)

      if User.current
        headers['X-FS-USER-ID'] = User.current.id
        headers['X-FS-USER-NAME'] = User.current.name
      end

      # user_privileged_workspace_ids is required for alerts - search filter and bulk action calls
      headers['X-FS-USER-WORKSPACE-IDS'] = user_privileged_workspace_ids if user_privileged_workspace_ids
      headers
    end

    def app_key_header
      {
        'Authorization' => JwtHelper.build_bearer(secret: AuthHelper.get_service_secret(:ams))
      }.tap do |hsh|
        hsh['X-FW-ORIGINAL-DOMAIN'] = current_account.full_domain if ems_config.present?
        hsh['X-FW-PRODUCT-ACCOUNT-ID'] = current_account.id if ems_config.present?
      end
    end

    def current_account
      @account ||= Account.current
    end

    def current_workspace
      @current_workspace ||= if @workspace_id
        current_account.workspaces_from_cache_by_display_ids[@workspace_id]
      else
        Workspace.current
      end
    end

    def ems_config
      # First ams config is picked, since secret, url and domain are common for all ams configs in an account
      @config ||= Ams.account_config&.config
    end

    def full_domain
      ems_config[:url]
    end

    def channel_endpoint?
      @channel_endpoint ||= @endpoint.starts_with?(Constants::CHANNEL_URI)
    end

    def account_endpoint?
      @account_endpoint ||= @endpoint.starts_with?(Constants::CHANNEL_ENDPOINTS[:ams_account])
    end

    def workspace_create?
      @workspace_create ||= @endpoint.starts_with?(Constants::CHANNEL_ENDPOINTS[:workspace]) && @method.eql?(:POST) && !Config.alert_management(current_workspace)
    end

    def user_privileged_workspace_ids
      @accessible_workspace_ids.join(",") unless @accessible_workspace_ids.nil?
    end

  end
end
