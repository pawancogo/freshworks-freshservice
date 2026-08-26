# frozen_string_literal: true
module ServiceBot
  class MsteamsController < ServiceBot::ApplicationController
    skip_before_action :load_object
    before_action_for_account :check_if_msp_client, mode: :msp, only: [:show]

    ALLOWED_CONFIG_PARAMS = [:agent_updated, :reply_added, :note_added, :status_or_priority_changed, :group_updated,
                             :service_request, :agent_change_approval, :requester_ticket_reply_added, :requester_ticket_resolved,
                             :requester_service_request_approval, :requester_change_approval, :ml_suggestions, :mandate_business_rules, :testing_mode, { testing_group: [:team_name, :group_parent_id, :realm_team_id, :channel_name, :users] }]

    ALLOWED_REQUEST_PARAMS = ALLOWED_CONFIG_PARAMS + [:existing_whitelist_groups, :new_whitelist_groups, :opt_for_advance_va]

    def update
      if validator.valid?
        begin
          whitelist_channels.call
          update_app_settings
          update_gen_ai_configs
          turn_off_slack_virtual_agent
          render_data({ configs: app_configs.msteams_notification_configs(params[:tenant_id]) })
        rescue StandardError => e
          Rails.logger.error "Failed to Update Ms Teams Config :: #{e.message}"
          render_request_error(:va_config_update_failed, :unprocessable_entity, code: 'va_config_update_failed')
        end
      else
        render_custom_errors(validator, true)
      end
    end

    def show
      render_data(msteams_json)
    end

    private

    def permitted_params
      return {} if params[:configs].blank?
      permitted = params[:configs].permit(ALLOWED_REQUEST_PARAMS).merge(tenant_id: params[:tenant_id]).compact
      permitted.with_indifferent_access
    end

    def update_app_settings
      WorkspaceStrategies::Helpers::ServiceBot.fetch(:update_app_settings, current_tenant, filtered_permitted_params)
      update_test_mode_configs
      current_tenant.save!
    end

    def filtered_permitted_params
      permitted_params.slice(*ALLOWED_CONFIG_PARAMS)
    end

    def whitelist_channels
      ServiceBot::Msteams::WhitelistChannelsHandler.new(params: params)
    end

    def current_tenant
      # single tenancy: fetch installed_app for account
      # multi tenancy: fetch current bot by tenant_id
      @_current_tenant ||= WorkspaceStrategies::Helpers::ServiceBot.fetch(:msteams_current_tenant, params)
    end

    def installed_app
      @installed_app ||= current_account.installed_app_data(Integrations::Constants::APP_NAMES[:msteams]).presence
    end

    def validator
      @_validator ||= ServiceBot::Validators::MsteamsValidation.new(params)
    end

    def msteams_json
      app_configs.call
    end

    def app_configs
      @_app_configs ||= ServiceBot::Msteams::AppConfigs.new
    end

    def update_gen_ai_configs
      return if legacy_va_account? && permitted_params.dig(:ml_suggestions).present? || (!params.key?(:opt_for_advance_va) && !permitted_params.key?(:ml_suggestions))
      ServiceBot::GenAiConfigs.enable_flags if params[:opt_for_advance_va].present? || (permitted_params.dig(:ml_suggestions) && !legacy_va_account?)
      ServiceBot::GenAiConfigs.update_freddy_configs(va_summarized: va_summarized)
    end

    def opt_for_advance_va
      params[:opt_for_advance_va]
    end

    def turn_off_slack_virtual_agent
      return if Account.current.mee_va_legacy_cx?
      slack_app = current_account.installed_app_data(:service_bot_slack)
      return if slack_app.blank? or current_tenant.configs[:inputs]['ml_suggestions']
      slack_app.configs['virtual_agent'] = false
      slack_app.save!
    end

    def va_summarized
      case
      when params.key?(:opt_for_advance_va)
        opt_for_advance_va
      when !legacy_va_account?
        permitted_params.dig(:ml_suggestions)
      else
        false
      end
    end

    def legacy_va_account?
      Account.current.mee_va_legacy_cx?
    end

    def update_test_mode_configs
      return unless testing_config_in_params?
      current_tenant.configs = ServiceBot::VaTestingConfig.new(:ms_teams, current_tenant.configs, permitted_params).call
    end

    def testing_config_in_params?
      permitted_params.key?(:testing_mode) || permitted_params.key?(:testing_group)
    end

    # TODO: Remove this and use verify_workspace_access! once we do the multi-tenancy for msp-msteams
    def check_if_msp_client
      access_denied unless params[:workspace_id].to_i == Client::MSP_CLIENT_DISPLAY_ID
    end
  end
end
