# frozen_string_literal: true

module Ocs
  module Channel
    module DmScope
      module Message
        class TicketCreated
          attr_reader :payload, :callback_meta

          def initialize(payload:, callback_meta:)
            @payload = payload
            @callback_meta = callback_meta
          end

          def call
            ServiceBot::Actions::PostMessage.new(payload: message).call
          end

          private

          def message
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: dm_context,
              template: payload[:template],
              template_params: notify_params
            ).dm_payload
          end

          def dm_context
            { user_email: payload[:user_email], channel_type: payload[:channel_type] }
          end

          def template_params_args
            {
              ticket_display_id: payload[:ticket_display_id],
              user_email: payload[:user_email],
              ocs_user_scope: payload[:ocs_user_type],
              callback_meta: callback_meta,
              shift_name: payload[:shift_name],
              channel_type: payload[:channel_type],
              private_note_text: payload[:private_note_text],
              notification_type: payload[:notification_type],
              performer_name: payload[:notifier_name]
            }
          end

          def notify_params
            template_builder.new(
              template_params_args
            ).ticket_created_params
          end
        end
      end
    end
  end
end
