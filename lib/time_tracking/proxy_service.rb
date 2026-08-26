# frozen_string_literal: true

module TimeTracking
  class ProxyService
    include TimeTracking::RenderConcern

    def initialize(args, endpoint, method, options = {})
      @params = args
      @endpoint = endpoint
      @method = method
      @options = options
    end

    def perform
      ServiceHelpers::ServiceClient.new(headers, @params.to_json, @method, url, service_handler).make_request
    end

    private

    def headers
      {
        'Content-Type' => 'application/json',
        'x-request-id' => Thread.current[:message_uuid],
        'X-Forwarded-For' => Thread.current[:client_ip],
        'Authorization' => "Bearer #{generate_jwt_auth_token}",
        'X-FW-ORIGINAL-DOMAIN' => Account.current.full_domain
      }
    end

    def generate_jwt_auth_token
      payload = {
        iat: Time.now.to_i,
        exp: (Time.now.to_i + AuthHelper.token_expiry_time),
        iss: AppConfig['app_name'].downcase,
        product: AppConfig['app_name'].downcase,
        account_id: current_account.id.to_s,
        account_domain: current_account.full_domain,
        user_id: get_user_id_for_proxy,
        privileges: @options[:skip_user_privileges] ? bypass_user_privileges : TimeTracking::Privileges.for(User.current),
      }

      payload[:user] = agent_additional_fields if User.current&.agent?

      JWT.encode(payload, secret)
    end

    # we are using few api's exposed by microservice to get data required, in those cases the current user might or might not have
    # access to the data, so we are bypassing the user privileges check and passing the edit_time_entries privilege to the service.
    def bypass_user_privileges
      Account.current.workspaces_from_cache_by_display_ids.each_with_object([]) do |(workspace_id), privilege_data|
        privilege_data << {
          workspace_id: workspace_id, privileges: default_full_privileges.to_s
        }
      end
    end

    def secret
      AuthHelper.get_service_secret(:time_tracking_service)
    end

    def tt_url
      @tt_url ||= TimeTracking::Constants::Base::TTAAS_MGMT_CONFIG[:endpoint]
    end

    def url
      "#{tt_url}#{@endpoint}"
    end

    def service_handler
      :time_tracking_service
    end

    def current_account
      Account.current
    end

    def get_user_id_for_proxy
      User.current.present? ? User.current.id.to_s : current_account.system_user_from_cache.id.to_s
    end

    def default_full_privileges
      TimeTracking::Privileges.privileges.values.sum { |value| 2**value }
    end
  end
end
