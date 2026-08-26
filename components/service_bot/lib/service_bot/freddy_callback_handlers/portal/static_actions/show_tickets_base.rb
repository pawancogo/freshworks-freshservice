# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Portal
      module StaticActions
        class ShowTicketsBase < BaseIntent
          include StaticActions::Concerns::EntityFilterConcern

          MAX_LIST_SIZE = 10

          private

          def template_name
            tickets.blank? ? :simple_message : :tickets_list
          end

          def template_params
            params = {
              message: message,
              tickets: tickets
            }
            params[:raise_a_ticket] = true if tickets.blank?
            params
          end

          def message
            if tickets.blank?
              I18n.t('integrations.portal_template.no_ticket_to_list')
            elsif filter_by_entity? && tickets_fallback_occurred?
              I18n.t('integrations.portal_template.tickets_show_fallback_all', status: status)
            elsif filter_by_entity?
              I18n.t('integrations.portal_template.tickets_show_filtered_by_entity', status: status, entities: entities.join(', '))
            else
              I18n.t('integrations.portal_template.tickets_show_generic', status: status)
            end
          end

          def scope
            raise NotImplementedError, "Subclasses must implement #scope"
          end

          def status
            raise NotImplementedError, "Subclasses must implement #status"
          end

          def mime_type
            tickets.blank? ? 'text/md' : 'card/tickets'
          end

          def tickets
            @_tickets ||= begin
              query = base_tickets_query.includes(:responder, :ticket_status)
              if filter_by_entity?
                filtered_query = apply_entity_filter(query)
                filtered_tickets = filtered_query.send(scope)
                                       .order(id: :desc)
                                       .limit(MAX_LIST_SIZE)
                @tickets_fallback = filtered_tickets.empty? # Track if fallback occurred
                filtered_tickets.empty? ? base_tickets_query.send(scope).order(id: :desc).limit(MAX_LIST_SIZE) : filtered_tickets
              else
                query.send(scope)
                     .order(id: :desc)
                     .limit(MAX_LIST_SIZE)
              end
            end
          end

          def base_tickets_query
            User.current.tickets.exclude_archived_ws.visible.non_onboarding
          end

          private

          def tickets_fallback_occurred?
            @tickets_fallback == true
          end
        end
      end
    end
  end
end
