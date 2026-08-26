# frozen_string_literal: true

module StatusPage
  module Migrations
    # ServicesImportService is responsible for importing services from a JSON file,
    # processing each service, and exporting a service mapping JSON file.
    class ServicesImportService < BaseService
      private

      attr_reader :services_ci_type, :service_mapping_json, :services_json

      def pre_migrate_setup
        @services_ci_type = Cmdb::CiType.services
        @service_mapping_json = get_id_mappings.presence || reader.call(module_name: :service_mapping, default_value: {})
        @services_json = reader.call(module_name: :services, default_value: {})
        set_id_mappings_in_redis
      end

      # Main method to start the import process.
      # Reads the services JSON, processes each service starting from the index stored in Redis,
      # and exports the updated service mapping JSON.
      #
      # @return [void]
      def migrate
        begin
          raise StatusPage::Exceptions::ImportException.new('Services asset type disabled', self.class.name) if services_ci_type.disabled?
          return if services_json.blank?

          log_info("Total services to import: #{services_json['service_details'].size}")
          start_index = imported_index
          services_json['service_details'][start_index..].each do |service|
            process_service(service)
            increment_imported_index
          end
        end
      end

      def set_id_mappings_in_redis
        set_id_mappings(service_mapping_json) if get_id_mappings.blank?
      end

      def post_migrate_actions
        @service_mapping_json = get_id_mappings
        writer.call(module_name: :service_mapping, data: service_mapping_json) if service_mapping_json.present?
        delete_id_mappings
        mark_imported
      end

      # Processes a single service by creating it and updating the service mapping JSON.
      #
      # @param fst_service [Hash] The service data to be processed.
      # @return [void]
      def process_service(fst_service)
        if service_mapping_json[fst_service['id'].to_s].present?
          log_info("Service with ID: #{fst_service['id']} already imported")
          return
        end

        service = nil
        ActiveRecord::Base.transaction do
          service = create_service(fst_service)
        end
        add_to_service_mapping_json(fst_service, service)
      end

      # Creates a new service in the CMDB.
      #
      # @param service [Hash] The service data to be created.
      # @return [Cmdb::ConfigItem] The created service.
      def create_service(service)
        ci = Workspace.current.config_items.new(ci_type: services_ci_type, name: service['name'], skip_mandatory_check: true, skip_default_unique_check: true)
        ci.save!
        ci
      end

      # Adds a service to the service mapping JSON.
      #
      # @param fst_service [Hash] The original service data.
      # @param service [Cmdb::ConfigItem] The newly created service.
      # @return [void]
      def add_to_service_mapping_json(fst_service, service)
        log_id_mapping_info(fst_service['id'], service.id, module_name)
        add_id_mappings(fst_service['id'], {
          'service_id' => service.id,
          'external_display_id' => service.display_id
        }.to_json)
      end

      def module_name
        'services'
      end

      def id_mappings_redis_key
        format(Redis::RedisKeys::FRESHSTATUS_MIGRATION_SERVICES_ID_MAP, account_id: current_account.id)
      end
    end
  end
end
