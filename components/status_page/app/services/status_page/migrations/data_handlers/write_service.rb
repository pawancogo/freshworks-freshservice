# frozen_string_literal: true

module StatusPage
  module Migrations
    module DataHandlers
      class WriteService < ApplicationService
        def initialize(fst_account_id:)
          @fst_account_id = fst_account_id
        end

        def call(module_name:, data:)
          raise StatusPage::Exceptions::ImportException.new('Invalid module name') unless FILE_PATHS.key?(module_name)

          file_path = format(FILE_PATHS[module_name], fst_account_id: fst_account_id)
          CloudAdapter::Storage.store(file_path, data.to_json, S3_CONFIG[:freshstatus_migration_bucket], { region: PodConfig['GLOBAL_REGION'] })
        rescue => e
          raise StatusPage::Exceptions::ImportException.new("Failed to write #{module_name} data with error: #{e.message}")
        end

        private

        attr_reader :fst_account_id

        FILE_PATHS = {
          account_data: '%{fst_account_id}/fservice_mapping/account_data.json',
          agents_mapping: '%{fst_account_id}/fservice_mapping/agents.json',
          service_mapping: '%{fst_account_id}/fservice_mapping/services.json',
          incident_ticket_mapping: '%{fst_account_id}/fservice_mapping/incident_ticket_mapping.json',
          maintenances_mapping: '%{fst_account_id}/fservice_mapping/maintenances.json',
          changes_mapping: '%{fst_account_id}/fservice_mapping/changes.json',
          canned_responses_mapping: '%{fst_account_id}/fservice_mapping/canned_responses.json'
        }.deep_freeze

        private_constant :FILE_PATHS
      end
    end
  end
end
