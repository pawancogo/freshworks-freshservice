# frozen_string_literal: true
module Middleware
  class TrustedIp

    SKIPPED_SUBDOMAINS = %w(admin billing partner signup email login)
    SKIPPED_PATHS = ["/notification/product_notification", "/helpdesk/theme.css", "/api/_/iam/authenticate"]
    
    def initialize(app)
      @app = app
    end

    def call(env)
      env['CLIENT_IP'] ||= Rack::Request.new(env).ip()
      req_path = env['PATH_INFO']

      return @app.call(env) if SKIPPED_SUBDOMAINS.include?(env["HTTP_HOST"].split(".")[0])
      return @app.call(env) if SKIPPED_PATHS.include?(env["PATH_INFO"])

      @domain_mapping = DomainMapping.fetch_by_domain(env["SERVER_NAME"])
      env['SHARD'] ||= @domain_mapping&.shard
      return @app.call(env) if env['SHARD'].nil? && !Rails.env.development?

      if env['SHARD'].present?
        Sharding.run_on_shard(env['SHARD'].shard_name) do
          account_id = env['SHARD'].account_id
          if ::Account.current.try(:id) == account_id
            @current_account = ::Account.current
          else
            @current_account = ::Account.fetch_by_id(account_id)
            raise DomainNotReady unless @current_account
            @current_account.make_current
          end

          # Proceed only if user_credentials_id is present(i.e., authenticated user) or api request.
          # added to validate mobile req
          if native_mobile_req?(env["HTTP_USER_AGENT"]) || !env['rack.session']['user_credentials_id'].nil?
            if trusted_ips_enabled?
              current_user_id = (@current_account.er_server_side_session_mgmt? && env["HTTP_X_FW_AUTH_USER_ID"].present?) ? fetch_user_id_from_req_headers(env["HTTP_X_FW_AUTH_USER_ID"]) : env['rack.session']['user_credentials_id']
              return set_response(req_path, 403, "/unauthorized.html", 'Your IPAddress is blocked by the administrator') unless valid_ip(env['CLIENT_IP'], current_user_id, env["HTTP_USER_AGENT"])
            end
          end
        end
      end
      @app.call(env)
    rescue DomainNotReady => ex
      set_response(req_path, 404, "/DomainNotReady.html", 'Your data is getting moved to a new datacenter')
    ensure
      Thread.current[:account] = nil
    end

    private

    def portal_level_whitelisting?
      @current_account.esm_multiple_portals_itsm? && !@current_account.msp_enabled?
    end

    def find_portal_from_request
      return if @domain_mapping.blank?
      if @domain_mapping.domain == @current_account.full_domain
        @current_account.main_portal_from_cache
      else
        ::Portal.find_by(id: @domain_mapping.portal_id) || @current_account.main_portal_from_cache
      end
    end

    def trusted_ips_enabled?
      return false unless @current_account.features_included?(:whitelisted_ips)

      if portal_level_whitelisting?
        @current_portal = find_portal_from_request
        return false unless @current_portal
        whitelisted_ip = @current_portal.whitelisted_ip_from_cache
        whitelisted_ip.present? && whitelisted_ip[:enabled]
      else
        (@current_account.whitelisted_ip_from_cache || {})[:enabled]
      end
    end

    def fetch_user_id_from_req_headers(fw_user_id)
      return if fw_user_id.blank?
      FsApi::Auth::FreshidHeimdallAuthentication.new.fetch_original_user(fw_user_id)&.id
    end

    def whitelisted_ip_config
      if portal_level_whitelisting?
        @current_portal.whitelisted_ip_from_cache
      else
        @current_account.whitelisted_ip_from_cache
      end
    end

    def valid_ip(current_ip, current_user_id, http_user_agent = nil)
      return true if current_user_id && applies_to_agent?(current_user_id)

      whitelisted_ip_config.ip_ranges.each do |ip|
        return true if ip_is_in_range?(IPAddress(ip[:start_ip]), IPAddress(ip[:end_ip]), IPAddress(current_ip))
      end
      false
    end

    def applies_to_agent?(current_user_id)
      whitelisted_ip_config.applies_only_to_agents &&
        !@current_account.users.find_by(id: current_user_id).agent?
    end

    def ip_is_in_range?(start_ip, end_ip, current_ip)
      current_ip_version = current_ip.ipv4? ? "ipv4?" : "ipv6?"
      if start_ip.send(current_ip_version) && end_ip.send(current_ip_version)
        return true if current_ip >= start_ip && current_ip <= end_ip
      end
    end

    def set_response(req_path, api_status, location_header, message)
      if req_path.starts_with?('/api/')
        [api_status, {"Content-type" => "application/json"}, [{message: message}.to_json]]
      else
        [302, {"Location" => location_header}, [message]]
      end
    end

    def native_mobile_req?(http_user_agent)
      Current.native_mobile = http_user_agent && Mobile::Constants::INDEXED_SUPPORTED_MOBILE_AGENTS.any? do |pattern|
         http_user_agent.include?(pattern)
      end
    end
  end
end
