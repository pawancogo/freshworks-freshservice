# frozen_string_literal: true

module Communication
  module Channels
    module Zoom
      module EventHandlers
        class WorkspaceAppConnected
          def initialize(params:, application:)
            @params = params.deep_symbolize_keys
            @zoom_app = application
            Rails.logger.info("[Zoom][WorkspaceAppConnected] Received installation event - Account: #{params.dig(:client, :account_id)}, Version: #{params.dig(:client, :app_version)}")
            Rails.logger.info("[Zoom][WorkspaceAppConnected] Application passed: #{application.inspect}")
          end

          def call
            return if zoom_app.nil? || invalid_channel_params? || channel_id_exists?
            update_configs
          end

          private

          attr_reader :params, :zoom_app

          def channel_id_exists?
            exists = zoom_app.configs.dig(:inputs, :channel_id).present?
            Rails.logger.info("[Zoom][WorkspaceAppConnected] Channel ID already exists - Account: #{params.dig(:client, :account_id)}, existing channel_id: #{zoom_app.configs.dig(:inputs, :channel_id)}") if exists
            exists
          end

          def update_configs
            account_id = params.dig(:client, :account_id)
            version = params.dig(:client, :app_version)

            zoom_app.configs[:install_status] = :completed
            if version.present?
              zoom_app.configs[:app_version] = version
            else
              Rails.logger.info("[Zoom][WorkspaceAppConnected] Account: #{account_id} - app_version is missing or blank in event data")
            end
            zoom_app.configs[:inputs] = {
              channel_id: channel_id,
              tenant_id: channel_unique_id
            }
            zoom_app.save!
          end

          def application
            Integrations::Application.find_by(name: Integrations::Constants::APP_NAMES[:zoom])
          end

          def invalid_channel_params?
            if channel_id.nil? || channel_unique_id.nil?
              Rails.logger.info("[Zoom][WorkspaceAppConnected] Invalid channel params - channel_id: #{channel_id}, channel_unique_id: #{channel_unique_id}")
              return true
            end
            false
          end

          def channel_id
            @_channel_id ||= params.dig(:client, :channel_id)
          end

          def channel_unique_id
            @_channel_unique_id ||= params.dig(:client, :channel_unique_id)
          end
        end
      end
    end
  end
end
