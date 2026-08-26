# frozen_string_literal: true

module StatusPage
  module Migrations
    class CannedResponsesImportService < BaseService
      private

      attr_reader :canned_responses_data, :canned_responses_mapping

      def pre_migrate_setup
        @canned_responses_data = reader.call(module_name: :canned_responses, default_value: {})['canned_responses']
        @canned_responses_mapping = get_id_mappings.presence || reader.call(module_name: :canned_responses_mapping, default_value: {})
        set_id_mappings_in_redis
        log_info("Total canned responses to import: #{canned_responses_data&.size}")
      end

      def set_id_mappings_in_redis
        set_id_mappings(canned_responses_mapping) if get_id_mappings.blank?
      end

      def migrate
        if canned_responses_data.blank?
          log_info('No canned responses to import')
          return
        end

        canned_responses_data.each do |canned_response_info|
          create_canned_response(canned_response_info)
        end
      end

      def canned_response_folder
        @canned_response_folder ||= Workspace.current.canned_response_folders.find_or_create_by!(name: 'Status page')
      end

      def create_canned_response(canned_response_info)
        return if already_imported?(canned_response_info['id'])

        retry_count = 0
        title = canned_response_info['name']
        canned_response = nil
        ActiveRecord::Base.transaction do
          begin
            canned_response = Workspace.current.canned_responses.create!(
              title: title,
              content_html: canned_response_info['description'],
              folder: canned_response_folder,
              helpdesk_accessible_attributes: {
                access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]
              }
            )
          rescue ActiveRecord::RecordInvalid => e
            if retry_count < MAX_RETRIES && e.message.include?('Name has already been taken')
              retry_count += 1
              title = "#{canned_response_info['name']} (#{retry_count})"
              retry
            end
            log_error("Failed to import canned response ID: #{canned_response_info['id']} with error: #{e.message}")
          end
        end
        add_to_canned_responses_mapping(canned_response_info['id'], canned_response.id) if canned_response.present?
      end

      def already_imported?(canned_response_id)
        return if canned_responses_mapping[canned_response_id.to_s].blank?

        log_info("Canned response with ID: #{canned_response_id} already imported")
        true
      end

      def add_to_canned_responses_mapping(fst_id, fs_id)
        log_id_mapping_info(fst_id, fs_id, module_name)
        add_id_mappings(fst_id, fs_id)
      end

      def handle_exception(exception)
        log_error("Failed to import canned responses with error: #{exception.message}")
      end

      def post_migrate_actions
        @canned_responses_mapping = get_id_mappings
        writer.call(module_name: :canned_responses_mapping, data: canned_responses_mapping) if canned_responses_mapping.present?
        delete_id_mappings
        mark_imported
      end

      def module_name
        'canned_responses'
      end

      def id_mappings_redis_key
        format(Redis::RedisKeys::FRESHSTATUS_MIGRATION_CANNED_RESPONSES_ID_MAP, account_id: current_account.id)
      end
    end
  end
end
