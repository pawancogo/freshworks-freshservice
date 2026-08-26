# frozen_string_literal: true
module Seeds
  module Account
    module Msp
      class TicketFields < Seeds::BaseFixture
        include Seeds::Helper::TicketFields

        def seed
          ticket_type_picklist_values = [
            { value: 'Incident', position: 1 }
          ]

          # Add Service Request ticket type if service catalog feature is available
          ticket_type_picklist_values << { value: 'Service Request', position: 2 } if current_account.features_included?(:service_catalog)

          seed_ticket_fields_data(ticket_type_picklist_values)
        end
      end
    end
  end
end
