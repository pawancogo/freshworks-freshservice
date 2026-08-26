# frozen_string_literal: true

module StatusPage
  module Migrations
    module Sync
      class TicketsImportService < BaseService
        private

        attr_reader :ticket_sp_incident_mapping, :status_page_configs

        def pre_migrate_setup
          @ticket_sp_incident_mapping = reader.call(module_name: :ticket_sp_incident_mapping, default_value: {})
          @status_page_configs = reader.call(module_name: :status_page_configs, default_value: {})
          log_info("Total count of status page ref id to be updated: #{ticket_sp_incident_mapping.size}")
        end

        def migrate
          if ticket_sp_incident_mapping.blank?
            log_info('No ticket status page ref id found to sync')
            return
          end

          create_module_mappings_for_tickets
        end

        def create_module_mappings_for_tickets
          raise StatusPage::Exceptions::ImportException.new('Status page config not found in S3', self.class.name) unless migrated_status_page_id

          mappings_to_insert = []

          # ticket_sp_incident_mapping uses ticket_id (internal id) as key
          Workspace.current.schema_less_tickets
                   .where(ticket_id: ticket_sp_incident_mapping.keys)
                   .find_each(batch_size: 100) do |schema_less_ticket|
            disruption_id = ticket_sp_incident_mapping[schema_less_ticket.ticket_id.to_s]
            mappings_to_insert << build_module_mapping(schema_less_ticket.ticket_id, disruption_id)
            # Update status_page_ref_id for backward compatibility in the same loop
            schema_less_ticket.update!(status_page_ref_id: disruption_id.to_i)
          end

          bulk_insert_mappings(mappings_to_insert)
        end

        def build_module_mapping(module_id, disruption_id)
          {
            account_id: current_account.id,
            status_page_id: migrated_status_page_id,
            module_id: module_id,
            module_type: StatusPage::Constants::MODULE_TYPES[:'Helpdesk::Ticket'],
            disruption_id: disruption_id.to_i
          }
        end

        # Read status_page_id from S3 config (same source as ConfigsImportService)
        def migrated_status_page_id
          status_page_configs['id']
        end

        def bulk_insert_mappings(mappings)
          return if mappings.empty?

          log_info("Inserting #{mappings.size} module mappings for tickets")
          StatusPage::ModuleMapping.import(mappings.first.keys, mappings.map(&:values))
        end

        def ensure_migrate_cleanup; end
      end
    end
  end
end
