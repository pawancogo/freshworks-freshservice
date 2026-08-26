# frozen_string_literal: true

module ServiceBot
  class GchatController < ServiceBot::ApplicationController
    skip_before_action :load_object
    before_action :set_locale, only: [:update]

    ALLOWED_CONFIG_PARAMS = [
      :agent_updated, :reply_added, :note_added, :status_or_priority_changed, :group_updated,
      :service_request, :agent_change_approval, :requester_ticket_reply_added, :requester_ticket_resolved,
      :requester_service_request_approval, :requester_change_approval,
      :auto_incident_creation,
      :mandate_business_rules,
      :virtual_agent,
      :testing_mode,
      { notifications: [:ticket_status_change, :ticket_reply, :sr_approval, :change_approval] },
      { testing_group: [:channel_name, { users: [] }] }
    ].freeze

    def show
      render_data(gchat_json)
    end

    def destroy
      set_channel_delete_key
      installed_app&.destroy
      head :no_content
    end

    def update
      if validator.valid?
        begin
          update_app_settings
          update_gen_ai_configs
          render_data(gchat_json)
        rescue StandardError => e
          Rails.logger.error "Failed to Update Gchat Config :: #{e.message}"
          render_request_error(:va_config_update_failed, :unprocessable_entity, code: 'va_config_update_failed')
        end
      else
        render_custom_errors(validator, true)
      end
    end

    private

    def gchat_json
      app_configs.call
    end

    def app_configs
      @_app_configs ||= ServiceBot::Gchat::AppConfigs.new
    end

    def permitted_config_params
      return {} if params[:configs].blank?
      permitted = params[:configs].permit(ALLOWED_CONFIG_PARAMS)
                               .compact
      permitted.with_indifferent_access
    end

    def update_app_settings
      current_space.configs = current_space.configs.deep_merge(permitted_config_params.except(:testing_mode, :testing_group))
      update_test_mode_configs
      current_space.save!
    end

    def current_space
      @_current_space ||= installed_app
    end

    def installed_app
      @installed_app ||= current_account.installed_app_data(:service_bot_gchat)
    end

    def validator
      @_validator ||= ServiceBot::Validators::GchatValidation.new(params)
    end

    def update_gen_ai_configs
      return if legacy_va_account? && permitted_config_params.dig(:virtual_agent).present? || (!params.key?(:opt_for_advance_va) && !permitted_config_params.key?(:virtual_agent))
      ServiceBot::GenAiConfigs.enable_flags if params[:opt_for_advance_va].present? || (permitted_config_params.dig(:virtual_agent) && !legacy_va_account?)
      ServiceBot::GenAiConfigs.update_freddy_configs(va_summarized: va_summarized)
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
      current_space.configs = ServiceBot::VaTestingConfig.new(:gchat, current_space.configs, permitted_config_params).call
    end

    def testing_config_in_params?
      permitted_config_params.key?(:testing_mode) || permitted_config_params.key?(:testing_group)
    end

    def set_channel_delete_key
      BaseRedis::set_key_and_expiry(
        Redis::RedisKeys::SERVICEBOT_CHANNEL_DELETED % { channel_type: :service_bot_gchat, account_id: current_account.id },
        Time.now.to_i,
        300
      )
    end
  end
end
