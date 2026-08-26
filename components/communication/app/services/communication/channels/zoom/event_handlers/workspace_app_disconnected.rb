# frozen_string_literal: true

module Communication
  module Channels
    module Zoom
      module EventHandlers
        class WorkspaceAppDisconnected
          def initialize(params:, application:)
            @params = params.deep_symbolize_keys
            @zoom_app = application
          end

          def call
            return unless valid_request?
            destroy_app
          end

          private

          attr_reader :params, :zoom_app

          def valid_request?
            zoom_app && zoom_app_channel_id.eql?(input_channel_id)
          end

          def zoom_app_channel_id
            zoom_app.configs.dig(:inputs, :channel_id)
          end

          def input_channel_id
            params.dig(:client, :channel_id)
          end

          def destroy_app
            zoom_app.destroy
          end
        end
      end
    end
  end
end
