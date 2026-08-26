# frozen_string_literal: true
# rubocop:disable all
# :nocov:
module InstanceManagement
  module Modules
    module Utils
      class CoRecordExporter
        include InstanceManagement::Modules::Helpers::BusinessObjectsHelper
        attr_accessor :source_account_id, :target_account_id, :folder_path, :path_info

        def initialize(params)
          @export_uid = SecureRandom.hex
          @source_account_id = params[:source_account_id]
          @target_account_id = params[:target_account_id]
          @folder_path = CO_RECORDS_EXPORT_PATH_LOCAL + "#{source_account_id}_#{target_account_id}/#{@export_uid}"
          create_export_folders
          @path_info = {
            zip_folder_path: @folder_path + '/zip',
            zip_file_path: @folder_path + '/zip/co_records.zip',
            records_file_path: @folder_path + '/co_records'
          }
        end

        def initialize_choices_hash(dt_meta, business_object)
          @choice_hash = {}
          dt_meta.each do |key, meta|
            field = resolve_field_for_choices(meta, business_object)
            next if field.blank?
            choice_id_attr = (meta[:model_class].eql?('ServiceCatalog::ReferenceFormField') || meta[:model_class].eql?('ServiceCatalog::ReferenceFormFieldChoice')) ? :id : :display_id
            if meta[:field_type].eql?('nested_field') && meta[:nested_field].blank?
              @choice_hash[meta[:level_one]] ||= {}
              @choice_hash[meta[:level_two]] ||= {}
              @choice_hash[meta[:level_three]] ||= {}
              if meta[:model_class].eql?('ServiceCatalog::ReferenceFormField') || field.class.name.eql?('ServiceCatalog::ReferenceFormField')
                nested = build_nested_choice_hashes_for_reference_form_field(field, choice_id_attr: choice_id_attr)
                @choice_hash[meta[:level_one]].merge!(nested[:level_one])
                @choice_hash[meta[:level_two]].merge!(nested[:level_two])
                @choice_hash[meta[:level_three]].merge!(nested[:level_three])
              else
                next unless field.respond_to?(:picklist_values)
                field.picklist_values.each do |picklist_value|
                  next unless picklist_value.respond_to?(:picklist_values)
                  @choice_hash[meta[:level_one]][picklist_value.public_send(choice_id_attr).to_s] = picklist_value.api_name
                  picklist_value.picklist_values.each do |sub_picklist_value|
                    @choice_hash[meta[:level_two]][sub_picklist_value.public_send(choice_id_attr).to_s] = sub_picklist_value.api_name
                    sub_vals = sub_picklist_value.respond_to?(:picklist_values) ? sub_picklist_value.picklist_values : []
                    @choice_hash[meta[:level_three]].merge!(picklist_values_to_h(sub_vals, key_attr: choice_id_attr, value_attr: :api_name).transform_keys(&:to_s))
                  end
                end
              end
            elsif meta[:field_type].eql?('custom_dropdown')
              next unless field.respond_to?(:picklist_values)
              @choice_hash[key.to_s] = picklist_values_to_h(field.picklist_values, key_attr: choice_id_attr, value_attr: :api_name).transform_keys(&:to_s)
            end
          end
        end

        def execute(api_names)
          Account.current.business_objects.where(api_name: api_names).each do |business_object|
            export_records(business_object)
          end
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

              lego_records = records_entity.data.map { |record| record.data }
              lego_records = transform_lego_records(lego_records, dt_meta, business_object, relationship_field_entity_hash)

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

        private

        def transform_lego_records(lego_records, dt_meta, business_object, relationship_field_entity_hash = {})
          dt_meta.keys.each do |field_name|
            next if dt_meta.dig(field_name, :skip)
            next unless dt_meta.dig(field_name, :mod).present? || relationship_field_entity_hash.key?(field_name)
            field_values = lego_records.map { |lego_record| lego_record[field_name] }
            mapper_info = relationship_field_entity_hash.key?(field_name) ? fetch_lego_display_ids(field_values, relationship_field_entity_hash[field_name]) : fetch_api_name_id_mapper(field_name, field_values, business_object, dt_meta[field_name])
            lego_records.each do |lego_record|
              lego_record[field_name] = mapper_info[lego_record[field_name].to_s] || lego_record[field_name]
            end
          end
          lego_records
        end

        def fetch_api_name_id_mapper(field_name, field_values, business_object, field_meta)
          result = if field_meta[:item_field]
            item_field = find_item_field(field_meta)
            return {} if item_field.blank?

            choices = item_field.choices.select { |choice| choice.id.in?(field_values) }
            choices.collect { |choice| [choice.id, choice.api_name] }.to_h
          elsif field_meta[:field_type].eql?('nested_field') || field_meta[:field_type].eql?('custom_dropdown')
            (@choice_hash[field_name.to_s].presence || {}).slice(*field_values.map(&:to_s))
          else
            return {} if field_meta[:mod].blank?

            scope = Object.const_get(field_meta[:mod])
            return {} unless scope.respond_to?(:where)

            fetch_by = field_meta[:fetch_by] || :id
            query_hsh = {
              fetch_by => field_values,
              account_id: Account.current.id
            }

            case field_meta[:mod]
            when 'Cmdb::ConfigItem'
              query_hsh.merge!(deleted: false, disabled: false)

            when 'Itil::Status'
              query_hsh.merge!(custom_field_type: field_meta[:model_class])

            when 'User'
              # (<is a requester> AND <conditions as in the User.users scope>) OR <is an agent>)
              scope = scope.where(helpdesk_agent: false, deleted: false, blocked: false).and(User.where(user_role: nil).or(User.non_system_and_guest_users)).or(User.where(helpdesk_agent: true))
            end

            if scope.new.respond_to?(:workspace_id) && !field_meta[:reader_name].eql?('cabs')
              query_hsh.merge!(workspace_id: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, business_object.workspace_id])
            end

            scope.where(query_hsh).pluck(fetch_by, :api_name).to_h
          end
          result.stringify_keys
        end

        def upload_file_to_s3(business_object)
          export_path = CO_RECORDS_EXPORT_PATH_CLOUD % {
            src_account_id: business_object.account_id,
            trg_account_id: target_account_id,
            workspace_api_name: business_object.workspace.api_name,
            api_name: business_object.api_name
          } + '.zip'

          zip_files([path_info[:records_file_path]])

          s3_object = CloudAdapter::Storage.get_object(export_path, S3_CONFIG[:bucket])
          s3_object.upload_file(path_info[:zip_file_path], multipart_threshold: 5 * 1024 * 1024)
        end

        def zip_files(file_list)
          Zip::File.open(path_info[:zip_file_path], Zip::File::CREATE) do |zipfile|
            file_list.each do |file|
              zipfile.add(File.basename(file), file)
            end
          end
        end 

        def create_export_folders
          FileUtils.mkdir_p folder_path
          FileUtils.mkdir_p folder_path + '/zip'
        end
      end
    end
  end
end
# rubocop:enable all
# :nocov:
