# frozen_string_literal: true

module Ocs
  module Channel
    module DmScope
      module Message
        class TicketUpdated
          attr_reader :payload

          def initialize(payload:)
            @payload = payload
          end

          def call
            ServiceBot::Actions::PostMessage.new(payload: message).call if performer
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

          def notify_channel_params
            {
              ticket_display_id: payload[:ticket_display_id],
              user_email: payload[:user_email],
              callback_meta: {},
              action_id: payload[:action_id],
              performer_name: performer.name,
              performer_id: payload[:performer_id],
              private_note_text: payload[:private_note_text],
              channel_type: payload[:channel_type],
              action_response_code: payload[:action_response_code],
              already_escalated_user_name: payload[:already_escalated_user_name],
              notification_type: payload[:notification_type],
              error: payload[:error]
            }
          end

          def notify_params
            template_builder.new(
              notify_channel_params
            ).ticket_updated_params
          end

          def template_builder
            Ocs::Channel::DmScope::TemplateParamsBuilder
          end

          def performer
            @_performer ||= Account.current.users.active(true).find_by(id: payload[:performer_id])&.make_current
          end
        end
      end
    end
  end
end
