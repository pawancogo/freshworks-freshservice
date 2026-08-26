# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Gchat
      module StaticActions
        module Tickets
          TICKET_CREATED_AT_FORMAT = '%a, %d %b, %Y at %I:%M %p'
          REQUESTER_LIST_SIZE = 6

          def show_my_tickets_params
            show_tickets(scope: :unresolved, status: :open)
          end

          def show_my_closed_tickets_params
            show_tickets(scope: :resolved_and_closed_tickets, status: :resolved)
          end

          def show_my_pending_tickets_params
            show_tickets(scope: :unresolved, status: :pending)
          end

          def show_tickets(scope:, status:)
            tickets_list = tickets_for_gchat(scope)
            return empty_tickets_template_params if tickets_list.empty?

            tickets_list_params(tickets_list: tickets_list, status: status)
          end

          def empty_tickets_template_params
            @_gchat_raise_a_ticket_for_empty = true
            base_template_params.merge(message: I18n.t('integrations.service_bot.gchat.static_empty_results'))
          end

          def tickets_list_message_text(status:, count:)
            if status == :resolved
              I18n.t('integrations.service_bot.gchat.show_my_closed_tickets_message', count: count)
            else
              I18n.t('integrations.service_bot.gchat.show_my_open_tickets_message', count: count)
            end
          end

          def tickets_list_params(tickets_list:, status:)
            {
              message: tickets_list_message_text(status: status, count: tickets_list.size),
              tickets: tickets_list,
              tickets_count: tickets_list.size
            }.merge(gchat_context_switch_list_extras)
          end

          def tickets_for_gchat(scope)
            tickets = User.current.tickets.exclude_archived_ws.visible
              .includes(:responder, :ticket_status, :department)
              .non_onboarding
              .send(scope)
              .order(id: :desc)
              .limit(REQUESTER_LIST_SIZE)
            tickets.map do |ticket|
              {
                id: ticket.human_display_id,
                subject: ticket.subject,
                status: ticket.ticket_status&.name || ticket.status_name,
                assigned_to: ticket.responder&.name || 'None',
                created_at: ticket.created_at.strftime(TICKET_CREATED_AT_FORMAT),
                ticket_url: ServiceBot::Helpers::Ticket::UrlHelper.support_ticket_url(ticket)
              }
            end
          end
        end
      end
    end
  end
end
