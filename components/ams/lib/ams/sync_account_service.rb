# frozen_string_literal: true

module Ams
  class SyncAccountService < ApplicationService
    include Constants

    def perform
      return if Ams.enabled_in_current_account? || it_workspaces.empty?

      enable_alert_automator
      register
    end

    private

    def register
      begin
        @response = ProxyService.new(payload, CHANNEL_ENDPOINTS[:accounts], :POST).perform
        save_config if @response.code == 200
      rescue RestClient::Exception, Circuitbox::ServiceFailureError, Circuitbox::OpenCircuitError => e
        NewRelic::Agent.notice_error(e)
      end
    end

    def it_workspaces
      @it_workspaces ||= current_account.workspaces.select do |workspace|
        workspace.it_like_template?
      end
    end

    def payload
      { workspaces: workspace_payload }.tap do |hsh|
        hsh[:account] = account_payload if Ams.account_config.blank?
        hsh[:flags] = ams_temp_flags if ams_temp_flags.present?
        hsh[:sandbox] = sandbox_payload if sandbox_account?
      end
    end

    def sandbox_account?
      current_account.current_instance&.cloned?
    end

    def sandbox_payload
      {
        PAYLOAD_KEY[:sandbox_account] => true,
        PAYLOAD_KEY[:parent_account_id] => current_account.current_instance.parent_account_id
      }
    end

    def account_payload
      {
        PAYLOAD_KEY[:account_id] => current_account.id,
        PAYLOAD_KEY[:name] => current_account.name,
        PAYLOAD_KEY[:system_user_id] => system_user.id,
        PAYLOAD_KEY[:freshid_org_uid] => current_account.organisation&.org_uid,
        PAYLOAD_KEY[:full_domain] => current_account.full_domain
      }
    end

    def workspace_payload
      it_workspaces.map { |workspace| { display_id: workspace.display_id, state: workspace.state } }
    end

    def system_user
      @user ||= current_account.system_user_from_cache
    end

    def workspace_ams_config_exist?(workspace)
      workspace.ams_enabled?
    end

    def ams_temp_flags
      @ams_temp_flags ||= current_account.account_additional_settings.flags.slice(*Ams.temp_flags)
    end

    def enable_alert_automator
      current_account.enable_alert_automator! unless current_account.alert_automator?
    end

    def save_config
      current_workspace = Workspace.current
      parsed_response[:workspace_ids].each do |workspace_id|
        workspace = current_account.workspaces_from_cache_by_display_ids[workspace_id]
        next if workspace.blank?

        workspace.make_current
        Config.alert_management = {
          ams_account_id: parsed_response[:id],
          secret: parsed_response[:secret],
          url: parsed_response[:url],
          workspace: workspace
        }
      end

      current_workspace&.make_current
    end

    def parsed_response
      @parsed_response ||= JSON.parse(@response.body).deep_symbolize_keys!
    end
  end
end
