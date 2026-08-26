# frozen_string_literal: true

module ServiceCatalog
  module ServiceObjects
    class RteDowngradeService
      def call
        Rails.logger.info("RteDowngradeService: Starting RTE field archival for account #{Account.current.id}")

        total_archived_shared_field_count = 0
        total_archived_item_field_count = 0

        Account.current.workspaces_from_cache.each do |workspace|
          workspace.make_current
          begin
            workspace_shared_field_count = archive_rte_shared_fields(workspace)
            workspace_item_field_count = archive_rte_fields_in_catalog_items(workspace)

            total_archived_shared_field_count += workspace_shared_field_count
            total_archived_item_field_count += workspace_item_field_count

            log_workspace_completion(workspace, workspace_shared_field_count, workspace_item_field_count)
          rescue => e
            Rails.logger.error("RteDowngradeService: Error archiving RTE fields in workspace #{workspace.display_id} for account #{Account.current.id}:" \
                                 " #{e.message}\n#{e.backtrace.join("\n")}")
            NewRelic::Agent.notice_error(e, { description: "RteDowngradeService failed in workspace #{workspace.display_id} for account #{Account.current.id}" })
          ensure
            Workspace.reset_current
          end
        end
        Rails.logger.info("RteDowngradeService: Completed archival for account #{Account.current.id}. " \
                            "Archived #{total_archived_shared_field_count} shared fields and #{total_archived_item_field_count} catalog item fields.")
      end

      private

      def archive_rte_shared_fields(workspace)
        reference_form = workspace.service_catalog_reference_form
        return 0 if reference_form.blank?

        archived_field_count = 0
        archived_field_ids = []

        reference_form.flat_fields.each do |field|
          next unless field.rich_text_field?
          next if field.deleted || field.archived?

          # Use the Service Object to ensure standard logic runs, but skip the sync worker
          update_params = {
            id: field.id,
            field_options: { archived: 'true' },
            skip_derived_field_sync: true, # Custom param to signal skipping the sync worker in this specific case
          }
          response = ::ReferenceForm::ServiceObjects::UpdateField.new(update_params, reference_form, field).call

          archived_field_count += 1 if response.success
          archived_field_ids << field.id
        end

        return 0 if archived_field_count.zero?
        Rails.logger.info("RteDowngradeService: Successfully archived #{archived_field_count} RTE shared fields in workspace #{workspace.display_id}. " \
                            "Field IDs: [#{archived_field_ids.join(', ')}]")
        archived_field_count
      rescue => e
        Rails.logger.error("RteDowngradeService: Failed to archive RTE shared fields in workspace #{workspace.display_id}: #{e.message}")
        return 0
      end

      # Archive RTE fields in Catalog Item
      def archive_rte_fields_in_catalog_items(workspace)
        archived_count = 0
        workspace.catalog_items.active.find_each(batch_size: Catalog::ApiItemConstants::DEFAULT_BATCH_SIZE) { |item| archived_count += archive_item_rte_fields(item) }
        archived_count
      end

      def archive_item_rte_fields(item)
        modified_field_hashes = []
        modified_field_ids = []

        item.flat_fields.each do |field|
          next unless field.rich_text_field?
          next if field.deleted || field.archived?
          # Modified fields for central push
          modified_field_hashes << {
            id: field.id,
            name: field.name,
            type: field.type,
            label: [field.label],
            archived: 'true'
          }

          field.field_options[:archived] = 'true'
          modified_field_ids << field.id
        end

        return 0 if modified_field_hashes.empty?
        item.modified_fields = modified_field_hashes
        item.save!
        Rails.logger.info("RteDowngradeService: Successfully archived #{modified_field_hashes.size} RTE custom fields in catalog item #{item.id}. " \
                            "Field IDs: [#{modified_field_ids.join(', ')}]")
        modified_field_hashes.size
      rescue => e
        Rails.logger.error("RteDowngradeService: Failed to archive RTE fields in item #{item.id}: #{e.message}")
        return 0
      end

      def log_workspace_completion(workspace, shared_count, item_count)
        Rails.logger.info(
          "RteDowngradeService: Workspace #{workspace.display_id} completed. " \
            "Archived #{shared_count} shared fields and #{item_count} catalog item fields."
        )
      end
    end
  end
end
