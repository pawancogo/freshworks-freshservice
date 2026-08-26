# frozen_string_literal: true

module Integrations
  module ServiceBot
    class GchatController < ApplicationController
      skip_before_action :check_session, only: [:oauth, :callback]
      skip_before_action :check_privilege, only: [:oauth, :callback]
      include Integrations::Marketplace::LayoutHelper
      ERROR = {
        'already_linked' => 'integrations.service_bot.gchat.already_linked',
        'access_denied' => 'integrations.service_bot.gchat.oauth_incomplete',
        'fw_internal_server_error' => 'integrations.service_bot.gchat.unknown',
        'unknown' => 'integrations.service_bot.gchat.unknown'
      }.tap { |h| h.default = 'integrations.service_bot.gchat.unknown' }.freeze

      def oauth
        url = gchat_oauth2_url
        if url.present?
          redirect_to url
        else
          Rails.logger.error('GChat OAuth: FreshChannel returned nil install_url')
          flash[:error] = t('integrations.service_bot.gchat.unknown')
          redirect_to gchat_entry_url
        end
      rescue StandardError => e
        Rails.logger.error "GChat OAuth error: #{e.class} - #{e.message}"
        safe_failure_redirect
      end

      def callback
        if params[:error_code]
          failure_render
        else
          success_render
        end
      rescue StandardError => e
        Rails.logger.error "GChat callback error: #{e.class} - #{e.message}\n#{e.backtrace&.first(10)&.join("\n")}"
        safe_failure_redirect
      end

      def update
        current_space.configs ||= {}
        current_space.configs = current_space.configs.deep_merge!(installed_application_params)
        if current_space.save
          flash[:notice] = t('flash.application.update.success')
          head :ok
        else
          flash[:error] = t('flash.application.update.error')
          head :unprocessable_entity
        end
      end

      private

      def installed_application
        @installed_application ||= current_account.installed_app_data(:service_bot_gchat)
      end

      def gchat_oauth2_url
        IntegrationServices::Services::ServiceBot::GchatOauthUrlGenerator.new(request: request,
                                                                              params: params).call
      end

      def installed_application_params
        params['gchat'].permit([
          { notifications: [:ticket_status_change, :ticket_reply, :sr_approval, :change_approval] },
          :virtual_agent,
          :setup_completed,
          :mandate_business_rules,
          :auto_incident_creation,
          :testing_mode,
          { testing_group: [:channel_name, :users] }
        ])
      end

      def success_render
        setup_gchat
        flash[:notice] = t('integrations.service_bot.gchat.authorization_completed')
        redirect_to "#{gchat_entry_url}#{settings_path}"
      end

      def setup_gchat
        save_gchat_configs.call
      end

      def save_gchat_configs
        @_save_gchat_configs ||= ::ServiceBot::Gchat::SaveConfigs.new(params: params)
      end

      def failure_render
        flash[:error] = params[:error_code] ? t(ERROR[params[:error_code]]) : t('integrations.service_bot.gchat.unknown')
        redirect_to gchat_entry_url
      rescue StandardError => e
        Rails.logger.error "GChat failure_render error: #{e.class} - #{e.message}"
        safe_failure_redirect
      end

      def safe_failure_redirect
        redirect_to '/a/admin/gchat'
      end

      def gchat_entry_url
        # TODO: Remove hardcoded Client::MSP_CLIENT_DISPLAY_ID when GChat supports multitenancy in MSP.
        gchat_entry_path = strictly_global? ? '/a/admin/gchat' : "/ws/#{Client::Constants::MSP_CLIENT_DISPLAY_ID}/a/admin/gchat"
        URI::HTTPS.build(host: current_account.host, path: gchat_entry_path).to_s
      rescue StandardError => e
        Rails.logger.error "GChat entry URL generation failed: #{e.message}"
        '/a/admin/gchat'
      end

      def update_version
        app = current_account.installed_app_data(:service_bot_gchat)
        return unless app

        app.configs ||= {}
        app.configs['version'] = ServiceBot.gchat_install_version
        return if app.save

        Rails.logger.error "Failed to update GChat version for account #{current_account.id}: #{app.errors.full_messages.join(', ')}"
      end

      def current_space
        @_current_space ||= ServiceBot::Gchat::CurrentSpace.new
      end

      def settings_path
        query_params.present? ? "/settings?#{query_params}" : '/settings'
      end

      def query_params
        {}.tap do |output|
          output[:setup] = 'true' unless save_gchat_configs.direct_call_or_upgrade?
        end.compact.to_query
      end

      def mod
        :service_bot
      end
    end
  end
end
