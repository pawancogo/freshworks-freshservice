# frozen_string_literal: true
module Sla
  module Escalation
    module Types
      class ResolutionTime
        attr_reader :current_tenant, :entity_public_service

        def initialize(current_tenant:, entity_public_service:)
          @current_tenant = current_tenant
          @entity_public_service = entity_public_service
        end

        def perform
          entities_enumerator
        end

        private

        def overdue_till
          @overdue_till ||= before_1_week
        end

        def entities_enumerator
          @entities_enumerator ||= entity_public_service.entities_enumerator_for_escalation(overdue_till, :resolution_time)
        end

        def before_1_week
          Time.zone.now + Helpdesk::SlaPolicy.escalation_time_names_by_key.first[0].abs
        end
      end
    end
  end
end
