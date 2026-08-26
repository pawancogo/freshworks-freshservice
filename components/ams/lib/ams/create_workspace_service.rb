# frozen_string_literal: true

# TODO: alert_ams_secondary_ws cleanup : need to clean up for this file when we are doing the secondary workspace cleanup

module Ams
  class CreateWorkspaceService
    include Constants
    def perform
      # alert_management_enabled? will now check ams config in workspace level if esm is enabled
      Rails.logger.info("CreateWorkspaceService: current_account.alert_management_enabled?: #{current_account.alert_management_enabled?.inspect} Workspace: #{Workspace.current.inspect}")
      return if current_account.alert_management_enabled?
      enable_ams_erm_flags unless ams_config_exist
      register
      save_config
    end

    private

    def register
      @response = ProxyService.new({ workspace: payload }, CHANNEL_ENDPOINTS[:workspace], :POST).perform
    end

    def current_account
      @account ||= Account.current
    end

    def current_workspace
      @workspace ||= Workspace.current
    end

    def system_user
      @user ||= current_account.system_user_from_cache
    end

    def account_payload
      {
        PAYLOAD_KEY[:account_id] => current_account.id,
        PAYLOAD_KEY[:name] => current_account.name,
        PAYLOAD_KEY[:system_user_id] => system_user.id,
        PAYLOAD_KEY[:freshid_org_uid] => current_account.organisation&.org_uid,
        PAYLOAD_KEY[:full_domain] => current_account.full_domain
      }.tap do |hsh|
        hsh[PAYLOAD_KEY[:flags]] = ams_temp_flags if ams_temp_flags.present?
        hsh[PAYLOAD_KEY[:sandbox]] = sandbox_payload if current_account.current_instance&.cloned?
      end
    end

    def sandbox_payload
      {
        PAYLOAD_KEY[:sandbox_account] => true,
        PAYLOAD_KEY[:parent_account_id] => current_account.current_instance.parent_account_id
      }
    end

    def workspace_payload
      {
        PAYLOAD_KEY[:workspace_id] => current_workspace.display_id,
        PAYLOAD_KEY[:workspace_state] => current_workspace.state
      }
    end

    def payload
      return workspace_payload if ams_config_exist
      account_payload.merge(workspace_payload)
    end

    def ams_config_exist
      Ams.account_config.present?
    end

    def ams_temp_flags
      @ams_temp_flags ||= Account.current.account_additional_settings.flags.slice(*Ams.temp_flags)
    end

    def enable_ams_erm_flags
      current_account.enable_alert_automator! unless current_account.alert_automator?
      current_account.enable_itom_alert_custom_fields! if im_sandbox_account? && itom_alert_custom_fields?
    end

    def save_config
      Config.alert_management = {
        ams_account_id: parsed_response[:account][:id],
        secret: parsed_response[:account][:secret],
        url: parsed_response[:account][:url],
        workspace: current_workspace
      }
    end

    def itom_alert_custom_fields?
      sandbox_account = Account.current
      return alert_field_in_source?(sandbox_account) if sandbox_account.detached_clone_account?

      Sharding.select_shard_of(sandbox_account.current_instance.source_account_id) do
        account = Account.fetch_by_id(sandbox_account.current_instance.source_account_id).make_current
        ActsAsTenant.current_tenant = account
        return account.itom_alert_custom_fields?
      end
    ensure
      ActsAsTenant.current_tenant = sandbox_account.make_current
    end

    def alert_field_in_source?(sandbox_account)
      cross_pod_meta = $redis_others.get(Itil::RedisKeys::IM_CROSS_POD_EXTRA_META % { account_id: sandbox_account.id })
      Rails.logger.info "Cross pod meta for account_id: #{sandbox_account.id}, meta: #{cross_pod_meta}"
      return if cross_pod_meta.blank?

      begin
        cross_pod_meta = JSON.parse(cross_pod_meta).deep_symbolize_keys!
      rescue JSON::ParserError => e
        Rails.logger.info "Error while parsing JSON :: #{e.inspect}"
        cross_pod_meta = {}
      end
      cross_pod_meta[:alert_custom_field] == 'true'
    end

    def im_sandbox_account?
      current_account.current_instance&.cloned?
    end

    def parsed_response
      @parsed_response ||= JSON.parse(@response.body).deep_symbolize_keys!
    end
  end
end
