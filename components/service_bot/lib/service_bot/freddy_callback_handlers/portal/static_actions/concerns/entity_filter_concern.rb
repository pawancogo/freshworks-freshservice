# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Portal
      module StaticActions
        module Concerns
          module EntityFilterConcern
            extend ActiveSupport::Concern

            MAX_ENTITIES = 3

            private

            def entities
              Array(intent_meta[:entity]).first(MAX_ENTITIES)
            end

            def filter_by_entity?
              enable_entity_filter? && entities.present?
            end

            def enable_entity_filter?
              false # Override in classes that include this
            end

            def entity_filter_conditions
              entities.map.with_index do |_, i|
                "(LOWER(helpdesk_tickets.subject) LIKE :q#{i} OR LOWER(helpdesk_ticket_bodies.description) LIKE :q#{i})"
              end.join(" OR ")
            end

            def entity_filter_params
              result = {}
              entities.each.with_index do |term, i|
                result[:"q#{i}"] = "%#{term.downcase}%"
              end
              result
            end

            def ticket_body_sql_join
              "LEFT OUTER JOIN helpdesk_ticket_bodies ON helpdesk_ticket_bodies.ticket_id = helpdesk_tickets.id AND helpdesk_ticket_bodies.account_id = helpdesk_tickets.account_id"
            end

            def apply_entity_filter(query)
              query
                .joins(ticket_body_sql_join)
                .includes(:ticket_body)
                .where(entity_filter_conditions, entity_filter_params)
            end
          end
        end
      end
    end
  end
end
