# frozen_string_literal: true

module ServiceBot
  module EventHandlers
    module Gchat
      class MessageDelivered
        ACTIONS = {
          TYPING: ServiceBot::Gchat::MessageDeliveredHandler::Streaming,
          SERVICEBOT_NOTIFICATION_THREAD: ServiceBot::Gchat::MessageDeliveredHandler::Notification,
          VA_SCOPE_SWITCH: ServiceBot::MessageDeliveredHandler::ContextSwitch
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
          delivery_anchor_present? && reference_id.present? && action_type.present?
        end

        def delivery_anchor_present?
          item = @params[:item].respond_to?(:with_indifferent_access) ? @params[:item].with_indifferent_access : @params[:item]
          return false if item.blank?

          case reference_id_type
          when 'SERVICEBOT_NOTIFICATION_THREAD'
            item[ServiceBot::ChannelConstants::GCHAT_EXT_CH_THREAD_ID_KEY].present? || item[:ext_ch_msg_id].present?
          else
            item[:ext_ch_msg_id].present?
          end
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
