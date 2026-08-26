# frozen_string_literal: true
module MarketplaceAppSeeding
  class RiskAssessmentWorker < BaseWorker
    sidekiq_options queue: :random_jobs, retry: 1

    RISK_ASSESSMENT_LABEL = 'Risk Assessment Questions And Answer'.freeze

    def perform(_args)
      # Determine which workspace to use
      ws_display_id = determine_target_workspace_id

      # Set the workspace as current
      workspace = Account.current.workspaces.find_by(display_id: ws_display_id)
      workspace.make_current

      # Create the fields (with duplicate label check)
      result = create_risk_assessment_fields(ws_display_id)

      ensure_workspace_mappings(result, ws_display_id)

      clear_change_field_caches(ws_display_id)

    rescue DuplicateFieldLabelError => e
      Rails.logger.warn("Risk Assessment field already exists: #{e.message}, skipping creation")
      # Don’t raise further — duplicate is expected scenario
    rescue => e
      Rails.logger.error("Unable to create risk assessment fields: #{e.class} - #{e.message}")
      raise e
    end

    private

    def determine_target_workspace_id
      if Account.current.workspaces.single_workspace_mode
        Workspace.primary_workspace.display_id
      else
        Account.current.global_workspace_from_cache.display_id
      end
    end

    def create_risk_assessment_fields(ws_display_id)
      next_position = Itil::ChangeField.workspace_fields(ws_display_id).count + 1

      fields = [
        {
          workspace_id: ws_display_id,
          label: RISK_ASSESSMENT_LABEL,
          field_type: 'custom_paragraph',
          required: false,
          required_for_closure: false,
          position: next_position,
          field_options: {
            'meta' => {
              'helptext' => 'This field was created and used by the Risk Assessment Marketplace App. Deleting this will cause the app to fail',
              'visible_in_portal' => false,
              'editable_in_portal' => false,
              'required_in_portal' => false,
              'visible_in_approvals_page' => false
            }
          }
        }
      ]
      validate_unique_labels!(fields)

      Marketplace::SeedCustomFormFields.create_change_fields(fields)
    end

    def validate_unique_labels!(fields)
      fields.each do |field_hash|
        label = field_hash[:label]
        raise DuplicateFieldLabelError, "Field label '#{label}' already exists" if field_label_exists_in_cache?(label)
      end
    end

    def field_label_exists_in_cache?(label)
      all_fields = Account.current.all_change_fields_from_cache
      all_fields.any? { |field| field.label == label }
    end

    def ensure_workspace_mappings(result, ws_display_id)
      # Since create_change_fields doesn't return the field data, we need to find the created fields
      # and use the position from the original field creation
      next_position = Itil::ChangeField.workspace_fields(ws_display_id).count
      # Find the field that was just created (should be the last one)
      field = Itil::ChangeField.where(workspace_id: ws_display_id, label: RISK_ASSESSMENT_LABEL).last
      return unless field

      # Check if this is a global workspace field
      if Workspace.find_by(display_id: ws_display_id)&.global_workspace?
        # For global workspace fields, create mappings for ALL workspaces
        create_mappings_for_all_workspaces(field, next_position)
      else
        # For local workspace fields, only create mapping for the current workspace
        create_mapping_for_workspace(field, ws_display_id, next_position)
      end
    end

    def create_mappings_for_all_workspaces(field, position)
      Account.current.workspaces_from_cache.each do |workspace|
        next if field.ws_field_mappings.where(workspace_id: workspace.display_id).exists?

        Rails.logger.info("Creating workspace mapping for field: #{field.name} in workspace: #{workspace.display_id}")

        # Use field's position for global workspace, get_max_position + 1 for others
        mapping_position =
          if workspace.global_workspace?
            position
          else
            get_max_position_for_workspace(workspace.display_id) + 1
          end

        Itil::CustomFormFieldWsMapping.create!(
          field_id: field.id,
          workspace_id: workspace.display_id,
          position: mapping_position,
          account_id: field.account_id
        )

        Rails.logger.info("Workspace mapping created for field #{field.name} in workspace #{workspace.display_id}")
      end
    end

    def create_mapping_for_workspace(field, workspace_id, position)
      return if field.ws_field_mappings.where(workspace_id: workspace_id).exists?

      Rails.logger.info("Creating workspace mapping for field: #{field.name} in workspace: #{workspace_id}")

      Itil::CustomFormFieldWsMapping.create!(
        field_id: field.id,
        workspace_id: workspace_id,
        position: position,
        account_id: field.account_id
      )

      Rails.logger.info("Workspace mapping created for field #{field.name} in workspace #{workspace_id}")
    end

    def get_max_position_for_workspace(workspace_id)
      Itil::CustomFormFieldWsMapping
        .joins(:itil_field)
        .where(
          account_id: Account.current.id,
          workspace_id: workspace_id,
          itil_custom_form_fields: { type: 'Itil::ChangeField' }
        )
        .maximum(:position).to_i
    end

    def clear_change_field_caches(ws_display_id)
      # Standard cache clearing pattern used throughout the codebase
      Account.current.clear_change_fields_from_cache
      Cache::Memcache::Workspace.clear_field_caches(
        account_id: Account.current.id,
        entity: 'Itil::ChangeField',
        workspace_id: ws_display_id
      )
    end

    class DuplicateFieldLabelError < StandardError; end
  end
end
