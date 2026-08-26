# frozen_string_literal: true

module StatusPage
  module Migrations
    module Sync
      class MaintenanceImportService < BaseService
        private

        attr_reader :maintenance_sp_mapping, :status_page_configs

        def pre_migrate_setup
          @maintenance_sp_mapping = reader.call(module_name: :maintenance_sp_mapping, default_value: {})
          @status_page_configs = reader.call(module_name: :status_page_configs, default_value: {})
          log_info("Total count of status page ref id to be updated: #{maintenance_sp_mapping.size}")
        end

        def migrate
          if maintenance_sp_mapping.blank?
            log_info('No maintenance status page ref id found to sync')
            return
          end

          create_module_mappings_for_maintenances
        end

        def create_module_mappings_for_maintenances
          raise StatusPage::Exceptions::ImportException.new('Status page config not found in S3', self.class.name) unless migrated_status_page_id

          mappings_to_insert = []

          Workspace.current.change_windows.maintenance_windows
                   .where(id: maintenance_sp_mapping.keys)
                   .find_each(batch_size: 100) do |maintenance_window|
            disruption_id = maintenance_sp_mapping[maintenance_window.id.to_s]
            mappings_to_insert << build_module_mapping(maintenance_window.id, disruption_id)
            # Update status_page_ref_id for backward compatibility in the same loop
            maintenance_window.update!(status_page_ref_id: disruption_id.to_i)
          end

          bulk_insert_mappings(mappings_to_insert)
        end

        def build_module_mapping(module_id, disruption_id)
          {
            account_id: current_account.id,
            status_page_id: migrated_status_page_id,
            module_id: module_id,
            module_type: StatusPage::Constants::MODULE_TYPES[:'Itil::ChangeWindow'],
            disruption_id: disruption_id.to_i
          }
        end

        # Read status_page_id from S3 config (same source as ConfigsImportService)
        def migrated_status_page_id
          status_page_configs['id']
        end

        def bulk_insert_mappings(mappings)
          return if mappings.empty?

          log_info("Inserting #{mappings.size} module mappings for maintenances")
          StatusPage::ModuleMapping.import(mappings.first.keys, mappings.map(&:values))
        end

        def ensure_migrate_cleanup; end
      end
    end
  end
end
