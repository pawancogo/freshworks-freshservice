# frozen_string_literal: true
module ServiceBot
  module ExperienceHandler
    module Msteams
      module Group
        class UpdateTicket
          include ServiceBot::ExperienceHandler::Msteams::PayloadHelper
          include ServiceBot::Msteams::Notifications::TicketNotificationHelper

          def initialize(params:)
            @params = params
          end

          def call
            set_default_locale
            update_ticket ? success_message : error_view
          end

          private

          def update_ticket
            ticket.responder_id = agent.id
            ticket.save_ticket!
          end

          def success_message
            post_ticket_audit_trail_in_channel_thread
            response('success')
          end

          def post_ticket_audit_trail_in_channel_thread
            ServiceBot::Actions::PostMessage.new(payload: channel_payload).call
          end

          def channel_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: group_context,
              template: :text_message,
              template_params: { message: I18n.t('answer_bot.agent_assign') }
            ).teams_channel_payload
          end

          def group_context
            { channel_type: 'ms_teams', group_id: channel_id, channel_thread_id: realm_thread_id }
          end

          def ticket
            @_ticket ||= Account.current.tickets.find_by(display_id: payload['ticket_id'])
          end

          def agent
            Account.current.users.technicians.find_by(email: payload['selected_agent'])
          end

          def error_view
            response('failed')
          end

          def response(message)
            ServiceBot::Actions::MessagePayloadFactory.new(
              template: :_simple_message_msteams,
              template_params: { message: I18n.t("answer_bot.agent_assign_#{message}"), width: 'small' }
            ).task_fetch_payload
          end

          def set_default_locale
            I18n.locale = I18n.default_locale if payload['set_default_locale']
          end
        end
      end
    end
  end
end
