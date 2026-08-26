# frozen_string_literal: true
module Seeds
  module Account
    module Itsm
      class TicketFields < Seeds::BaseFixture
        include Seeds::Helper::TicketFields

        def seed
          ticket_type_picklist_values = [
            { value: 'Incident', position: 1 },
            { value: 'Service Request', position: 2 },
            { value: 'Case', position: 3 },
            { value: 'Query', position: 4 },
            { value: 'Issue', position: 5 },
            { value: 'Request', position: 6 }
          ]
          # During ESM → ITSM → ESM transitions, we need to re-seed the default ticket types
          # (e.g., "Incident", "Service Request") and also ensure their positions are reset
          # sequentially so ordering stays consistent.

          if current_account.esm_cloud_type?
            essential_keys = TicketConstants::ESSENTIAL_TICKET_BY_NAME.keys
            ticket_type_picklist_values.select! { |val| essential_keys.include?(val[:value]) }
            idx = 1
            ticket_type_picklist_values.each do |val|
              val[:position] = idx
              idx += 1
            end
          end
          seed_ticket_fields_data(ticket_type_picklist_values)
        end
      end
    end
  end
end
