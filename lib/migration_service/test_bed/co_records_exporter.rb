# frozen_string_literal: true

module MigrationService
  module TestBed
    class CoRecordsExporter < InstanceManagement::Modules::Utils::CoRecordExporter
      include MigrationService::TestBed::Helper
      CO_RECORDS_EXPORT_PRESIGNED_PATH = "co_records_export/%{src_account_id}_%{trg_account_id}/presigned_data.yml"
      CO_RECORDS_EXPORT_ZIP_FILE_PATH = "co_records_export/%{src_account_id}_%{trg_account_id}/co_records.zip"

      def execute(api_names)
        presigned_data = {}
        Account.current.business_objects.where(api_name: api_names).each do |business_object|
          export_records(business_object)
          presigned_data[business_object.workspace.api_name] ||= {}
          export_path = CO_RECORDS_EXPORT_PATH_CLOUD % {
            src_account_id: business_object.account_id,
            trg_account_id: target_account_id,
            workspace_api_name: business_object.workspace.api_name,
            api_name: business_object.api_name
          } + '.zip'
          presigned_data[business_object.workspace.api_name][business_object.api_name] = CloudAdapter::Storage.get_object(export_path, S3_CONFIG[:bucket])
        end

        presigned_data.each do |_ws_api_name, bo_obj_hash|
          bo_obj_hash.each_key do |bo_api_name|
            bo_obj_hash[bo_api_name] = bo_obj_hash[bo_api_name].presigned_url(:get, expires_in: 7.hours.to_i)
          end
        end

        s3_path = CO_RECORDS_EXPORT_PRESIGNED_PATH % {
          src_account_id: source_account_id,
          trg_account_id: target_account_id
        }

        CloudAdapter::Storage.store(s3_path, presigned_data.to_yaml, S3_CONFIG[:bucket])
        s3_object = CloudAdapter::Storage.get_object(s3_path, S3_CONFIG[:bucket])
        s3_object.presigned_url(:get, expires_in: 7.hours.to_i)
      end

      def export_records(business_object)
        begin
          next_page_link = nil
          dt_meta = bo_fields_meta(business_object)
          initialize_choices_hash(dt_meta, business_object)
          relationship_field_entity_hash = fetch_lookup_entity_mapper(business_object)
          file = File.open(path_info[:records_file_path], 'w')

          loop do
            records_entity = business_object.fetch_paginated_lego_records(business_object.lego_entity_id, next_page_link, { page_size: IM_RECORD_PAGE_SIZE, bo_public_api: true })
            next_page_link = records_entity.links.dig('next', 'href')

            lego_records = records_entity.data.map(&:data)
            lego_records = transform_lego_records(lego_records, dt_meta, business_object, relationship_field_entity_hash)
            lego_records = anonymize_lego_records(lego_records, business_object)

            file.puts(lego_records.to_json)
            break if next_page_link.blank?
          end

          file.close
          upload_file_to_s3(business_object)
        rescue => e
          Rails.logger.info("Expection while exporting records - #{e.message} - backtrace - #{e.backtrace.join('\n')}")
        ensure
          FileUtils.rm_rf(folder_path)
          create_export_folders
        end
      end

      def anonymize_lego_records(lego_records, business_object)
        field_type_hsh = business_object.lego_fields.each_with_object({}) do |field, hash|
          hash[field.type] ||= []
          hash[field.type] << field.name
        end

        [Lego::Constants::FIELD_TYPES[:text], Lego::Constants::FIELD_TYPES[:paragraph]].each do |field_type|
          field_type_hsh[field_type].each do |field_name|
            lego_records.each do |lego_record|
              lego_record[field_name.to_sym] = shift_alpha(lego_record[field_name.to_sym])
            end
          end
        end

        lego_records
      end
    end
  end
end
