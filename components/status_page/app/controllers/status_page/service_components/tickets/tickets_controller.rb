# frozen_string_literal: true

module StatusPage
  module ServiceComponents
    module Tickets
      class TicketsController < ::StatusPage::ServiceComponents::ServicesController
        include ::StatusPage::TicketLoadable
        include ::StatusPage::ServiceComponents::TicketPublishableServiceValidator
        before_action :load_ticket, :change_current_workspace, :check_status_page_config
        before_action :validate_ticket, only: [:publishable_services, :publishable_itam_services]

        private

        def service_component_identifiers
          @service_component_identifiers ||= @ticket.config_service_items.pluck(:display_id) || []
        end

        def itam_service_component_identifiers
          @ticket.impacted_itam_services.pluck(:item_id)
        end
      end
    end
  end
end
