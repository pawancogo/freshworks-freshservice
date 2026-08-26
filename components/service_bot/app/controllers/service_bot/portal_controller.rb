# frozen_string_literal: true

module ServiceBot
  class PortalController < ServiceBot::ApplicationController
    PREVIEW_HEADER = 'Agent-Studio-Preview'

    skip_before_action :load_object
    skip_before_action :check_privilege, raise: false
    before_action :portal_va_enabled?
    # Agent Studio preview hits :message and :rts_config before the agent is deployed,
    # so VA may not yet be enabled on the portal.
    skip_before_action :portal_va_enabled?, if: :skip_portal_va_check?

    def message
      merge_preview_context!
      if validator.valid?
        message_handler.call
        render_data({ success: true }, status: :accepted)
      else
        render_errors(validator.errors)
      end
    end

    def experience
      merge_preview_context!
      response = experience_handler(params).call
      render_data(response[:response_data], status: response[:response_code])
    end

    def rts_config
      config = ServiceBot::Portal::RtsConfigBuilder.new(account: current_account, user: api_current_user).build
      return render_request_error(:rts_config_unavailable, :unprocessable_entity) if config.empty?
      render_data(config, status: :ok)
    end

    private

    def message_handler
      @_message_handler ||= IntegrationServices::Services::ServiceBot::EventHandlers::Portal::MessageReceived.new(params: params)
    end

    def validator
      @_validator ||= ServiceBot::Validators::PortalParamsValidator.new(params)
    end

    def portal_va_enabled?
      return if current_portal.va_enabled?
      render_request_error(:feature_not_enabled, :forbidden, message: I18n.t('integrations.service_bot.portal.feature_not_enabled'))
    end

    def experience_handler(params)
      ServiceBot::ExperienceHandler::Portal::ActionHandler.new(params: params)
    end

    def merge_preview_context!
      return if preview_params.blank?

      params.merge!(preview: true, bot_id: preview_params[:bot_id], bot_version_id: preview_params[:bot_version_id])
      params[:workflow_id] = preview_params[:workflow_id] if preview_params[:workflow_id].present?
      params[:workflow_version] = preview_params[:workflow_version] if preview_params[:workflow_version].present?
    end

    def skip_portal_va_check?
      action_name == 'rts_config' || preview_params.present?
    end

    def preview_params
      return @preview_params if instance_variable_defined?(:@preview_params)

      preview_header = request.headers[PREVIEW_HEADER]
      @preview_params = preview_header.blank? ? nil : JSON.parse(preview_header).with_indifferent_access
    rescue JSON::ParserError => e
      Rails.logger.warn("[VA Portal] Invalid #{PREVIEW_HEADER} header: #{e.message}")
      @preview_params = nil
    end
  end
end
