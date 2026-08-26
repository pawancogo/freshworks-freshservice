# frozen_string_literal: true

module StatusPage
  module Migrations
    module DataHandlers
      class ReadService < ApplicationService
        def initialize(fst_account_id:)
          @fst_account_id = fst_account_id
        end

        def call(module_name:, default_value: nil)
          raise StatusPage::Exceptions::ImportException.new('Invalid module name') unless FILE_PATHS.key?(module_name)

          file_path = format(FILE_PATHS[module_name], fst_account_id: fst_account_id)
          JSON.parse(CloudAdapter::Storage.read(file_path, S3_CONFIG[:freshstatus_migration_bucket], { region: PodConfig['GLOBAL_REGION'] }))
        rescue => e
          return default_value if default_value

          raise StatusPage::Exceptions::ImportException.new("Failed to read #{module_name} data with error: #{e.message}")
        end

        private

        attr_reader :fst_account_id

        FILE_PATHS = {
          status_page_configs: '%{fst_account_id}/sp_mapping/status_page_configs.json',
          agents: '%{fst_account_id}/agents.json',
          agents_mapping: '%{fst_account_id}/fservice_mapping/agents.json',
          services: '%{fst_account_id}/components.json',
          incidents: '%{fst_account_id}/incidents.json',
          incident_updates: '%{fst_account_id}/incident_updates.json',
          service_mapping: '%{fst_account_id}/fservice_mapping/services.json',
          incident_ticket_mapping: '%{fst_account_id}/fservice_mapping/incident_ticket_mapping.json',
          ticket_sp_incident_mapping: '%{fst_account_id}/sp_mapping/ticket_sp_incident_mapping.json',
          maintenances: '%{fst_account_id}/maintenances.json',
          maintenances_mapping: '%{fst_account_id}/fservice_mapping/maintenances.json',
          changes_mapping: '%{fst_account_id}/fservice_mapping/changes.json',
          maintenance_updates: '%{fst_account_id}/maintenance_updates.json',
          maintenance_sp_mapping: '%{fst_account_id}/sp_mapping/maintenance_sp_mapping.json',
          canned_responses: '%{fst_account_id}/canned_responses.json',
          canned_responses_mapping: '%{fst_account_id}/fservice_mapping/canned_responses.json',
          email_configuration: '%{fst_account_id}/email_configuration.json'
        }.deep_freeze

        private_constant :FILE_PATHS
      end
    end
  end
end
