# frozen_string_literal: true
module ServiceBot
  module Slack
    module Notifications
      module Dm
        class TicketReply
          include ServiceBot::Slack::Notifications::Dm::NotificationsHelper

          def initialize(params:)
            @params = params
            @workspace_id = @params.dig(:options, :workspace_id)
          end

          def call
            return unless ticket
            return if Account.current.mee_slack_auto_ticket_creation? && ticket.tags.exists?(name: ticket_tag)
            send_reply_note_notification
            send_attachment_notification
          end

          private

          def send_reply_note_notification
            ServiceBot::Actions::PostMessage.new(payload: reply_payload).call
          end

          def send_attachment_notification
            return if !note.document? || ServiceBot::Slack::CurrentWorkspace.new(workspace_id: realm_workspace_id).attachment_not_supported?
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
              channel_type: 'SLACK',
              realm_workspace_id: realm_workspace_id
            }
          end

          def template_name
            note.document? ? :ticket_document_reply : :ticket_reply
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
              template: :simple_message,
              template_params: { message: I18n.t('answer_bot.templates.reply_note_text', name: doer.name, note_body: note_data[:body]) }
            ).dm_payload
          end

          def va_template_params
            {
              note: note_data,
              buttons: buttons,
              doer_name: doer.name
            }
          end

          def gen_ai_template_params
            {
              parent_thread: dm_thread_id[:dm_thread_id].present?,
              message: I18n.t('answer_bot.slack.ticket_reply_gen_ai', user_handle: user_handle(doer), note_body: note_data[:body]),
              ticket_reference: I18n.t('answer_bot.slack.dm_thread_ticket_id_reference', subject: noteable_data[:subject].truncate(30), human_display_id: noteable_data[:human_display_id], ticket_link: noteable_data[:ticket_link])
            }
          end

          def noteable_data
            va_template_params.dig(:note, :notable)
          end

          def ticket_tag
            handover_config = Config.agent_handover_links&.config || {}
            channel = channel_context[:channel_type]&.to_sym
            handover_config.dig(channel, :ticket_tag)
          end
        end
      end
    end
  end
end
