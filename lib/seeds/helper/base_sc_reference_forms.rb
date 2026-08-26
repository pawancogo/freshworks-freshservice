# frozen_string_literal: true

# Base Service Catalog Reference Forms Seeder
#
# This base class provides common functionality for creating service catalog reference forms
# across different workspace types (MSP global workspace and ITSM workspaces).
#
# Subclasses must implement:
#   - workspace: Returns the workspace for which to create the reference form
#   - skip_reference_form_creation?: Returns boolean indicating if form creation should be skipped
#   - set_sc_shared_fields_limit: Optional method for setting service catalog shared fields limits

module Seeds
  module Helper
    module BaseScReferenceForms
      # Executes the seeding process for service catalog reference forms.
      #
      # @return [void]
      def seed
        return unless current_account.features_included?(:service_catalog)

        return if skip_reference_form_creation?

        create_service_catalog_reference_form(workspace)
      rescue => e
        Rails.logger.error "#{current_account.mode.capitalize} Service Catalog Reference Forms Fixtures failed: #{e.message}"
        Rails.logger.error "Backtrace:\n#{e.backtrace.join("\n")}"
      end

      private

      # Returns the workspace for creating the reference form.
      # Subclasses must implement this method.
      #
      # @return [Workspace] The workspace object.
      def workspace
        raise NotImplementedError, "Subclasses must implement workspace"
      end

      # Determines if reference form creation should be skipped.
      # Subclasses must implement this method.
      #
      # @return [Boolean] True if form creation should be skipped, false otherwise.
      def skip_reference_form_creation?
        raise NotImplementedError, "Subclasses must implement skip_reference_form_creation?"
      end

      # Creates a service catalog reference form for the given workspace.
      # Builds the form with a standardized name pattern and sets it as active.
      # Logs success or reports errors to NewRelic on failure.
      #
      # @param workspace [Workspace] The workspace for which to create the reference form.
      # @return [void]
      def create_service_catalog_reference_form(workspace)
        service_catalog_reference_form = workspace.build_service_catalog_reference_form(name: "wrkspace_#{workspace.display_id}_service_catalog_reference_form", active: true)
        service_catalog_reference_form.save!
        Rails.logger.info "Created service catalog reference form for workspace: #{workspace.display_id}"
      rescue => e
        NewRelic::Agent.notice_error(e, custom_params: {
          description: "Error creating service catalog reference form through fixtures for workspace with id = #{workspace.display_id}",
          form_errors: service_catalog_reference_form&.errors&.messages.to_s
        })
      end
    end
  end
end
