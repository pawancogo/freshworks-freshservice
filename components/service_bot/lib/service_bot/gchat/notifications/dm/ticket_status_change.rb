# frozen_string_literal: true
module ServiceBot
  module Gchat
    module Notifications
      module Dm
        class TicketStatusChange
          include ServiceBot::Gchat::Notifications::Dm::NotificationsHelper

          def initialize(params:)
            @params = params
          end

          def call
            send_ticket_status_change_notification
          end

          private

          def send_ticket_status_change_notification
            return unless ticket && ticket.requester_id != doer.id
            ServiceBot::Actions::PostMessage.new(payload: ticket_status_change_payload).call
          end

          def ticket_status_change_payload
            dm_thread_support? ? gen_ai_notification : va_notification
          end

          def ticket
            @ticket ||= Account.current.tickets.find_by(id: @params[:object_id])
          end

          def channel_context
            {
              user_email: User.current.email,
              channel_type: 'GCHAT'
            }
          end

          def buttons
            ServiceBot::Actions::ButtonsHelper.new(params: { ticket: ticket }).construct_buttons_list([:conversation_reply, :update_properties, :ticket_approval_status])
          end

          def doer
            @_doer ||= Account.current.users.find_by(id: @params[:options][:doer_id]) || Account.current.system_user_from_cache
          end

          def va_notification
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context,
              template: :gchat_ticket_status_change,
              template_params: template_params
            ).dm_payload
          end

          def gen_ai_notification
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context.merge(dm_thread_id).merge(ticket_reference_id),
              template: :gchat_gen_ai_ticket_notification,
              template_params: gen_ai_template_params
            ).dm_payload
          end

          def gen_ai_template_params
            {
              parent_thread: dm_thread_id[:dm_thread_id].present?,
              message: closing_status? ?
                I18n.t('answer_bot.gchat.ticket_resolved', status: template_params[:to_status]) :
                I18n.t('answer_bot.gchat.ticket_status_change', doer: doer.name, from_value: template_params[:from_status], to_value: template_params[:to_status]),
              ticket_reference: I18n.t('answer_bot.gchat.dm_thread_ticket_id_reference', subject: template_params[:subject].truncate(30), human_display_id: template_params[:human_display_id], ticket_link: template_params[:ticket_link])
            }
          end

          def closing_status?
            to_status_id = @params.dig(:options, :model_changes, :status)&.last
            Helpdesk::TicketStatus::RESOLVED_STATUSES.include?(to_status_id)
          end

          def template_params
            @_template_params ||= ::Ticket::TicketBlueprint.render_as_hash(ticket, view: :service_bot_ticket_status_change, options: @params[:options].merge(notify_to: User.current))
                                     .merge({ doer_name: doer.name, buttons: buttons, closing_status: closing_status? })
          end
        end
      end
    end
  end
end
