# frozen_string_literal: true

module ServiceBot
  module EventHandlers
    module Msteams
      class MessageDelivered
        ACTIONS = {
          TYPING: ServiceBot::MessageDeliveredHandler::Streaming,
          VA_SCOPE_SWITCH: ServiceBot::Msteams::MessageDeliveredHandler::ContextSwitch
        }.with_indifferent_access

        def initialize(input = {})
          @params = input[:params]
        end

        def call
          return unless valid_event?

          action_type.new(params: @params).call
        end

        private

        def valid_event?
          reference_id.present? && action_type.present?
        end

        def action_type
          ACTIONS[reference_id_type]
        end

        def reference_id
          @reference_id ||= @params.dig(:item, :reference_id)&.split(':')
        end

        def reference_id_type
          reference_id&.first
        end
      end
    end
  end
end
