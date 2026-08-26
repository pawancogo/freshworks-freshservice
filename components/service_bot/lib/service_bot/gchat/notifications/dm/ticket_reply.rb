# frozen_string_literal: true
module ServiceBot
  module Gchat
    module Notifications
      module Dm
        class TicketReply
          include ServiceBot::Gchat::Notifications::Dm::NotificationsHelper

          def initialize(params:)
            @params = params
          end

          def call
            return unless ticket
            send_reply_note_notification
            send_attachment_notification
          end

          private

          def send_reply_note_notification
            ServiceBot::Actions::PostMessage.new(payload: reply_payload).call
          end

          def send_attachment_notification
            return if !note.document? || ServiceBot::Gchat::CurrentWorkspace.new.attachment_not_supported?
            ServiceBot::Actions::PostMessage.new(payload: attachment_payload).call
          end

          def reply_payload
            dm_thread_support? ? gen_ai_notification : va_notification
          end

          def attachment_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context,
              template: template_name,
              attachment: attachment_params
            ).attachment_dm_payload
          end

          def note_data
            @_json_data ||= note.as_blueprint(view: :service_bot_ticket_note).deep_symbolize_keys!
          end

          def ticket
            @_ticket ||= note&.notable
          end

          def note
            @_note ||= Account.current.notes.visible.find_by(id: @params[:object_id])
          end

          def buttons
            ServiceBot::Actions::ButtonsHelper.new(params: { ticket: ticket }).construct_buttons_list([:conversation_reply, :update_properties, :ticket_approval_status])
          end

          def doer
            @_doer ||= Account.current.users.find_by(id: @params[:options][:doer_id]) || Account.current.system_user_from_cache
          end

          def channel_context
            {
              user_email: User.current.email,
              channel_type: 'GCHAT'
            }
          end

          def template_name
            note.document? ? :gchat_ticket_document_reply : :gchat_ticket_reply
          end

          def attachment_params
            { "type": "FILE", "media_url": note.requested_document.attachment.attachment_url_for_api(expires_in: 3.days.to_i) }
          end

          def va_notification
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context,
              template: template_name,
              template_params: va_template_params
            ).dm_payload
          end

          def gen_ai_notification
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context.merge(dm_thread_id).merge(ticket_reference_id),
              template: template_name,
              template_params: va_template_params
            ).dm_payload
          end

          def va_template_params
            {
              note: note_data,
              buttons: buttons,
              doer_name: doer.name
            }
          end
        end
      end
    end
  end
end
