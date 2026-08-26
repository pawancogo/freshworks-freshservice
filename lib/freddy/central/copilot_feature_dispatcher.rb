# frozen_string_literal: true

module Freddy
  module Central
    class CopilotFeatureDispatcher
      LOG_PREFIX = '[CopilotFeatureDispatcher]'
      class << self
        def handle_addon_feature_create
          process_feature_routes(:create)
        end

        def handle_addon_feature_destroy
          process_feature_routes(:destroy)
        end

        def handle_addon_feature_update(params: nil)
          process_feature_routes(:update, params: params)
        end

        private

        def process_feature_routes(action, params: nil)
          raise ArgumentError, "#{LOG_PREFIX} invalid action: #{action.inspect}" unless valid_action?(action)

          Rails.logger.info("[CopilotFeatureDispatcher] processing feature routes action=#{action} params=#{params.inspect}")
          handler_keys_for(action, params).each do |handler_key|
            CopilotFeatureHandlerFactory.build(handler_key, account: Account.current).call(action: action)
          end
        end

        def valid_action?(action)
          CopilotConstants::FEATURE_PAYLOAD_TYPES.key?(action.to_sym)
        end

        def handler_keys_for(action, params)
          if action.to_sym == :update
            return [] if params.blank?

            h = params.to_h.with_indifferent_access
            CopilotFeatureHandlerRegistry::UPDATE_HANDLER_KEYS.select { |key| h.key?(key) }
          else
            CopilotFeatureHandlerRegistry::HANDLERS_BY_ACTION.fetch(action.to_sym)
          end
        end
      end
    end
  end
end
