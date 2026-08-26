# frozen_string_literal: true

module Freshrelease
  class TicketsController < AssociationsController
    private

    def scoper
      permissible_incidents.visible
    end

    def fs_integratable_type
      INTEGRATABLE_TYPE_MAP['Incident']
    end

    def edit_access?(item)
      User.current.privilege?(:edit_ticket_properties, item)
    end
  end
end
