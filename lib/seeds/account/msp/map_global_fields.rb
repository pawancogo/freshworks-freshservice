# frozen_string_literal: true
module Seeds
  module Account
    module Msp
      class MapGlobalFields < Seeds::BaseFixture
        def seed
          map_ticket_fields
        end

        private

        def map_ticket_fields
          field_states = Helpdesk::TicketField::FIELD_STATES.dup
          mappings = current_account.ticket_fields.unscope(:includes, where: :state).where.not(field_type: 'default_workspace').where(state: [field_states[:active], field_states[:inactive]]).map do |field|
            Helpdesk::TicketFieldWsMapping.new(position: field.position, field_id: field.id, workspace_id: ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
          end
          Helpdesk::TicketFieldWsMapping.import! mappings, validate: false, on_duplicate_key_update: [:position, :field_id]
        end
      end
    end
  end
end
