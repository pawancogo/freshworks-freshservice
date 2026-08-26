# frozen_string_literal: true

module Communication
  module Channels
    module Zoom
      module EventHandlers
        class WorkspaceAppUpgraded
          def initialize(params:, application:)
            @params = params.deep_symbolize_keys
            @zoom_app = application
            Rails.logger.info("[Zoom][WorkspaceAppUpgraded] Received upgrade event - Account: #{params.dig(:client, :account_id)}, New Version: #{params.dig(:client, :app_version)}")
            Rails.logger.info("[Zoom][WorkspaceAppUpgraded] Application passed: #{application.inspect}")
          end

          def call
            return if zoom_app.nil? || invalid_upgrade_params?
            update_configs
          end

          private

          attr_reader :params, :zoom_app

          def invalid_upgrade_params?
            # Check if params are completely empty
            if params.blank?
              Rails.logger.info('[Zoom][WorkspaceAppUpgraded] Completely empty params received')
              return true
            end

            # Check if client params exist
            if params[:client].blank?
              Rails.logger.info("[Zoom][WorkspaceAppUpgraded] Missing client params - Account: #{params.dig(:client, :account_id)}")
              return true
            end

            # Check if app_version is present and not nil
            app_version = params.dig(:client, :app_version)
            if app_version.blank?
              Rails.logger.info("[Zoom][WorkspaceAppUpgraded] Missing or nil app_version - Account: #{params.dig(:client, :account_id)}")
              return true
            end

            false
          end

          def update_configs
            old_version = zoom_app.configs[:app_version]
            new_version = params.dig(:client, :app_version)
            account_id = params.dig(:client, :account_id)

            zoom_app.configs[:app_version] = new_version
            zoom_app.configs[:install_status] = :completed
            zoom_app.save!

            Rails.logger.info("[Zoom][WorkspaceAppUpgraded] Account: #{account_id} - Version updated from #{old_version} to #{new_version}")
          end

          def application
            Integrations::Application.find_by(name: Integrations::Constants::APP_NAMES[:zoom])
          end
        end
      end
    end
  end
end
