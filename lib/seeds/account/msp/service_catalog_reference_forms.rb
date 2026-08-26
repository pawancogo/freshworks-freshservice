# frozen_string_literal: true

# Service Catalog Reference Forms Seeder for MSP
#
# This seeder creates service catalog reference forms for global workspace in MSP accounts
# when the service catalog feature is enabled.
#
# Usage:
#   - Automatically runs during MSP account signup (via msp_fixtures.yml)
#   - Manual execution: Seeds::Account::Msp::ServiceCatalogReferenceForms.call (in Rails console)

module Seeds
  module Account
    module Msp
      class ServiceCatalogReferenceForms < Seeds::BaseFixture
        include Seeds::Helper::BaseScReferenceForms

        private

        def workspace
          current_account.global_workspace_from_cache
        end

        def skip_reference_form_creation?
          workspace.service_catalog_reference_form.present?
        end
      end
    end
  end
end
