# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Portal
      module StaticActions
        class ShowSpecificTicket < BaseIntent
          include ArchivalConcern
          include StaticActions::Concerns::EntityFilterConcern

          private

          def template_name
            ticket.present? ? :tickets_list : :simple_message
          end

          def template_params
            ticket.present? ? ticket_template_params : { message: I18n.t('answer_bot.ticket_not_found') }
          end

          def ticket_template_params
            {
              tickets: ticket,
              message:  I18n.t('integrations.portal_template.show_specfic_ticket')
            }
          end

          def ticket
            @_ticket ||= begin
              return ticket_by_display_id if ticket_display_id.present?
              return ticket_by_entity if filter_by_entity? && ticket_by_entity.exists?
            end
          end

          def ticket_by_display_id
            @_ticket_by_display_id ||= (Account.current.tickets.permissible(User.current).find_by(display_id: ticket_display_id) || fetch_archived_entity(ticket_display_id, true))
          end

          def base_tickets_query
            User.current.tickets.exclude_archived_ws.visible.non_onboarding.includes(:responder, :ticket_status)
          end

          def ticket_by_entity
            @_ticket_by_entity ||= apply_entity_filter(base_tickets_query).send(scope).order(id: :desc).limit(1)
          end

          def ticket_display_id
            match_data = query_text.match(/(?<type>INC|SR|CASE|QUERY|ISSUE|REQ|ALT)-(?<id>\d+)/i)
            match_data[:id] if match_data.present?
          end

          def enable_entity_filter?
            true
          end

          def query_text
            @params[:responses].first[:keyword_query]
          end

          def mime_type
            ticket.present? ? 'card/tickets' : 'text/md'
          end

          def scope
            :active
          end
        end
      end
    end
  end
end
