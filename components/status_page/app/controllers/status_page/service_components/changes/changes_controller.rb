# frozen_string_literal: true

module StatusPage
  module ServiceComponents
    module Changes
      class ChangesController < ::StatusPage::ServiceComponents::ServicesController
        include ::StatusPage::ChangeLoadable
        include ::StatusPage::ServiceComponents::ChangePublishableServiceValidator
        before_action :load_change, :change_current_workspace, :check_status_page_config
        before_action :validate_change, only: [:publishable_services, :publishable_itam_services]

        private

        def service_component_identifiers
          @service_component_identifiers ||= @change.config_service_items.pluck(:display_id) || []
        end

        def itam_service_component_identifiers
          @change.impacted_itam_services.pluck(:item_id)
        end
      end
    end
  end
end
