# frozen_string_literal: true

module ServiceBot
  class SlackController < ServiceBot::ApplicationController
    skip_before_action :load_object
    before_action :set_locale, only: [:update]
    before_action_for_account :ensure_workspace_access, mode: :msp, only: [:show]

    ALLOWED_CONFIG_PARAMS = [
      :auto_incident_creation,
      :mandate_business_rules,
      :virtual_agent,
      :testing_mode,
      { testing_group: [:channel_name, :users] },
      { notifications: [:ticket_status_change, :ticket_reply, :sr_approval, :change_approval] }
    ]

    def show
      render_data(slack_json)
    end

    def destroy
      delete_slack_workspace
      head :no_content
    end

    def update
      if validator.valid?
        begin
          if whitelist_service.call
            update_app_settings
            update_collaboration_settings
            update_gen_ai_configs
            turn_off_msteams_ml_config
            render_data(slack_json)
          else
            render_request_error(:whitelisting_failed, :unprocessable_entity, code: 'whitelisting_failed')
          end
        rescue StandardError => e
          Rails.logger.error "Failed to Update Slack Config :: #{e.message}"
          render_request_error(:va_config_update_failed, :unprocessable_entity, code: 'va_config_update_failed')
        end
      else
        render_custom_errors(validator, true)
      end
    end

    def workspaces
      render_data(workspaces_json)
    end

    private

    def whitelist_service
      @whitelist_service ||= ServiceBot::Slack::WhitelistGroupsService.new(params: params)
    end

    def workspaces_json
      ServiceBot::Slack::WorkspacesService.new(params: params).call
    end

    def slack_json
      app_configs.call
    end

    def app_configs
      @_app_configs ||= ServiceBot::Slack::AppConfigs.new
    end

    def permitted_config_params
      return {} if params[:configs].blank?
      permitted = params[:configs].except(:whitelisted_groups)
                               .permit(ALLOWED_CONFIG_PARAMS)
                               .merge(workspace_id: params[:workspace_id])
                               .compact
      permitted.with_indifferent_access
    end

    def update_app_settings
      current_workspace.configs = current_workspace.configs.deep_merge(permitted_config_params.except(:testing_mode, :testing_group))
      update_test_mode_configs
      current_workspace.save!
    end

    def current_workspace
      @_current_workspace ||= params[:workspace_id] ? workspace : installed_app
    end

    def workspace
      @_workspace ||= ServiceBot::Slack::WorkspaceResource.new(workspace_id: params[:workspace_id])
    end

    def update_collaboration_settings
      return if params[:collaboration].blank?

      collaboration_config.config = collaboration_config.config.merge(
        slack: { enabled: params[:collaboration][:enabled] }
      ).deep_merge(collaboration_workspace_details)
      collaboration_config.save!
    end

    def collaboration_workspace_details
      return {} unless params[:collaboration][:enabled]
      { slack: { workspace_id: workspace.remote_integratable_id } }
    end

    def installed_app
      @installed_app ||= current_account.installed_app_data(:service_bot_slack)
    end

    def collaboration_config
      @collab_configs ||= ::Config.collaboration
    end

    def validator
      @_validator ||= ServiceBot::Validators::SlackValidation.new(params)
    end

    def update_gen_ai_configs
      return if legacy_va_account? && permitted_config_params.dig(:virtual_agent).present? || (!params.key?(:opt_for_advance_va) && !permitted_config_params.key?(:virtual_agent))
      ServiceBot::GenAiConfigs.enable_flags if params[:opt_for_advance_va].present? || (permitted_config_params.dig(:virtual_agent) && !legacy_va_account?)
      ServiceBot::GenAiConfigs.update_freddy_configs(va_summarized: va_summarized)
    end

    def turn_off_msteams_ml_config
      return if Account.current.mee_va_legacy_cx?
      ms_teams_app = current_account.installed_app_data(:msteams)
      return if ms_teams_app.blank? or installed_app.configs['virtual_agent']
      ms_teams_app.configs[:inputs]['ml_suggestions'] = false
      ms_teams_app.save!
    end

    def va_summarized
      case
      when params.key?(:opt_for_advance_va)
        params[:opt_for_advance_va]
      when !legacy_va_account?
        permitted_config_params.dig(:virtual_agent)
      else
        false
      end
    end

    def legacy_va_account?
      Account.current.mee_va_legacy_cx?
    end

    def update_test_mode_configs
      return unless testing_config_in_params?
      current_workspace.configs = ServiceBot::VaTestingConfig.new(:slack, current_workspace.configs, permitted_config_params).call
    end

    def testing_config_in_params?
      permitted_config_params.key?(:testing_mode) || permitted_config_params.key?(:testing_group)
    end

    def delete_slack_workspace
      ServiceBot::Slack::Workspace::Remove.new(params: params).call
    end

    # TODO: Remove this and use verify_workspace_access! once we do the multi-tenancy for msp-slack
    def ensure_workspace_access
      access_denied unless params[:workspace_id].to_i == Client::MSP_CLIENT_DISPLAY_ID
    end
  end
end
