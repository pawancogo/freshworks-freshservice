# frozen_string_literal: true

# ITSM Service Catalog Reference Forms Seeder
#
# This seeder creates service catalog reference forms for ITSM workspaces
# when the service catalog feature is enabled.
#
# Usage:
#   - Automatically runs during ITSM workspace creation (via itsm_fixtures.yml)
#   - Manual execution: Seeds::Workspace::Itsm::ServiceCatalogReferenceForms.call (in Rails console)

module Seeds
  module Workspace
    module Itsm
      class ServiceCatalogReferenceForms < Seeds::BaseFixture
        include Seeds::Helper::BaseScReferenceForms

        private

        def workspace
          current_workspace
        end

        def skip_reference_form_creation?
          current_workspace.global? || current_workspace.deleted? || current_workspace.service_catalog_reference_form.present?
        end
      end
    end
  end
end
