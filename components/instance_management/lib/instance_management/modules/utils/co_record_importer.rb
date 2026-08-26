# frozen_string_literal: true
# rubocop:disable all
# :nocov:
module InstanceManagement
  module Modules
    module Utils
      class CoRecordImporter
        include InstanceManagement::Modules::Helpers::BusinessObjectsHelper
        attr_accessor :source_account_id, :target_account_id, :folder_path, :path_info, :api_name_lego_entiy_hsh, :relationship_fields, :upsert_job_info
        MAX_WAIT_TIME = 30 # seconds
        SLEEP_TIME = 1 # second

        def initialize(params)
          @import_uid = params[:import_uid] || SecureRandom.hex
          @source_account_id = params[:source_account_id]
          @target_account_id = params[:target_account_id]
          @api_name_lego_entiy_hsh = params[:api_name_lego_entiy_hsh]
          @folder_path = CO_RECORDS_IMPORT_PATH_LOCAL + "#{source_account_id}_#{target_account_id}/#{@import_uid}"
          @relationship_fields = Hash.new { |h, k| h[k] = Array.new }
          @upsert_job_info = {}
          create_import_folders
          @path_info = {
            zip_folder_path: @folder_path + '/zip',
            csv_folder_path: @folder_path + '/csv',
            zip_file_path: @folder_path + '/zip/co_records.zip',
            csv_file_path: @folder_path + '/csv/co_records.csv',
            records_file_path: @folder_path + '/co_records'
          }

          reg_key = 'CO_REC_CSV_UPM'
          @upsert_max = (BaseRedis.get_key(reg_key).presence || UPSERT_CSV_MAX_RECORDS).to_i
          (@upsert_max < 100) &&
            (@upsert_max = 100)
          @upsert_max -= (@upsert_max % 100)

          @csv_files_processing_info = {csvs: {}}
          @csv_files_processing_s3_paths =
            InstanceManagement::CoRecordsCsvWorker.csv_files_processing_s3_paths(@source_account_id, @target_account_id, @import_uid)
        end

        def initialize_choices_hash(dr_meta, business_object)
          @choice_hash = {}
          dr_meta.each do |key, meta|
            field = resolve_field_for_choices(meta, business_object)
            next if field.blank?
            choice_id_attr = (meta[:model_class].eql?('ServiceCatalog::ReferenceFormField') || meta[:model_class].eql?('ServiceCatalog::ReferenceFormFieldChoice')) ? :id : :display_id
            if meta[:field_type].eql?('nested_field') && meta[:nested_field].blank?
              @choice_hash[meta[:level_one]] ||= {}
              @choice_hash[meta[:level_two]] ||= {}
              @choice_hash[meta[:level_three]] ||= {}
              use_ref_form = meta[:model_class].eql?('ServiceCatalog::ReferenceFormField') || field.class.name.eql?('ServiceCatalog::ReferenceFormField')
              if use_ref_form
                nested = build_nested_choice_hashes_for_reference_form_field(field, choice_id_attr: choice_id_attr)
                @choice_hash[meta[:level_one]].merge!(nested[:level_one].invert)
                @choice_hash[meta[:level_two]].merge!(nested[:level_two].invert)
                @choice_hash[meta[:level_three]].merge!(nested[:level_three].invert)
              else
                next unless field.respond_to?(:picklist_values)
                field.picklist_values.each do |picklist_value|
                  next unless picklist_value.respond_to?(:picklist_values)
                  @choice_hash[meta[:level_one]][picklist_value.api_name] = picklist_value.public_send(choice_id_attr).to_s
                  picklist_value.picklist_values.each do |sub_picklist_value|
                    @choice_hash[meta[:level_two]][sub_picklist_value.api_name] = sub_picklist_value.public_send(choice_id_attr).to_s
                    sub_vals = sub_picklist_value.respond_to?(:picklist_values) ? sub_picklist_value.picklist_values : []
                    @choice_hash[meta[:level_three]].merge!(picklist_values_to_h(sub_vals, key_attr: :api_name, value_attr: choice_id_attr).transform_values(&:to_s))
                  end
                end
              end
            elsif meta[:field_type].eql?('custom_dropdown')
              next unless field.respond_to?(:picklist_values)
              @choice_hash[key.to_s] = picklist_values_to_h(field.picklist_values, key_attr: :api_name, value_attr: choice_id_attr).transform_values(&:to_s)
            end
          end
        end

        def execute(api_names)
          import_key = Itil::RedisKeys::IM_CO_RECORD_IMPORT % {
            source_account_id: source_account_id,
            target_account_id: target_account_id
          }
          mandatory_relationship_fields = Hash.new { |h, k| h[k] = Array.new }
          Account.current.business_objects.where(api_name: api_names).each do |business_object|
            ws_bo_api_name = "#{business_object.workspace.api_name}::#{business_object.api_name}"
            next if BaseRedis.smembers(import_key).include?(ws_bo_api_name)
            BaseRedis.sadd(import_key, ws_bo_api_name)
            lego_entity = load_entity(business_object.lego_entity_id)
            unmandate_fields(lego_entity, business_object.id, mandatory_relationship_fields)
            import_recods(business_object)
            set_display_id_in_redis(api_name_lego_entiy_hsh[business_object.api_name], business_object.lego_entity_id)
          end
          relationship_fields.reject! { |_ids, names| names.blank? } # removing the ids if no lookup fields are present

          @csv_files_processing_info[:s3_base_path] = @csv_files_processing_s3_paths[:s3_csv_processing_pass0]
          @csv_files_processing_info[:relationship_fields] = relationship_fields.presence || {}
          @csv_files_processing_info[:mandatory_relationship_fields] = mandatory_relationship_fields.presence || {}

          s3_file_path = @csv_files_processing_s3_paths[:s3_csv_processing_pass0_meta]
          CloudAdapter::Storage.store(s3_file_path, @csv_files_processing_info.to_json, S3_CONFIG[:bucket])

          skp = {
            account_id: Account.current.id,
            source_account_id: @source_account_id,
            target_account_id: @target_account_id,
            import_uid: @import_uid,
            concurrency: api_names.uniq.size,
            stage: ::InstanceManagement::CoRecordsCsvWorker::STAGES[:pass0],
          }
          jid = SidekiqWorker.enqueue(::InstanceManagement::CoRecordsCsvWorker, skp)

          ::Utils::TaggedLogger.info("Records CSV worker enqueued | jid = #{jid} | s3_paths = #{@csv_files_processing_s3_paths}",
            @import_uid, 'CoRecordsCsvWorker')
          ::Utils::TaggedLogger.info('message = pass 0 started', @import_uid, 'CoRecordsCsvWorker', 'checkpoint', 'begin')

          cs = Account.current.config_sets.find_by(operation_context: InstanceManagement::ConfigSet.operation_contexts[:clone_account])
          cs.presence || return

          cs.additional_data ||= {}
          cs.additional_data[:co_records_import_uid] = @import_uid
          cs.update_columns(additional_data: cs.additional_data)
        end

        def import_recods(business_object)
          begin
            read_data_from_s3(business_object)
            dr_meta = bo_fields_meta(business_object)
            initialize_choices_hash(dr_meta, business_object)
            file = File.open(path_info[:records_file_path], 'r')

            csv_headers = CSV_UPSERT_HEADERS + dr_meta.keys.map(&:to_s)
            snid = 0
            csv = nil

            file.each_line do |line|
              entity_records = JSON.parse(line)
              if snid.zero?
                csv = create_csv_file
                csv << csv_headers
              end

              resolve_entity_records(dr_meta, entity_records, business_object)

              snid = write_records_to_csv(csv, entity_records, csv_headers, snid, business_object.id)

              if snid.eql?(@upsert_max)
                snid = 0
                csv.close
                store_batch_csv_in_s3(business_object, @csv_files_processing_s3_paths[:s3_csv_processing_pass0])
              end
            end

            if snid < @upsert_max && csv.present?
              csv.close
              (snid != 0) && store_batch_csv_in_s3(business_object, @csv_files_processing_s3_paths[:s3_csv_processing_pass0])
            end
          ensure
            FileUtils.rm_rf(folder_path)
            create_import_folders
          end
        end

        def update_relationship_records(mandatory_relationship_fields, param_relationship_fields)
          wait_time = 0
          until upsert_job_statuses || wait_time == MAX_WAIT_TIME
            sleep(SLEEP_TIME)
            wait_time += 1
          end
          import_key = Itil::RedisKeys::IM_CO_RECORD_IMPORT_UPDATE % {
            source_account_id: source_account_id,
            target_account_id: target_account_id
          }
          Account.current.business_objects.where(id: param_relationship_fields.keys).each do |business_object|
            next if BaseRedis.smembers(import_key).include?(business_object.api_name)
            BaseRedis.sadd(import_key, business_object.api_name)
            update_all_records(business_object)
          end

          @csv_files_processing_info[:s3_base_path] = @csv_files_processing_s3_paths[:s3_csv_processing_pass1]
          @csv_files_processing_info[:relationship_fields] = param_relationship_fields.presence || {}
          @csv_files_processing_info[:mandatory_relationship_fields] = mandatory_relationship_fields.presence || {}

          s3_file_path = @csv_files_processing_s3_paths[:s3_csv_processing_pass1_meta]
          CloudAdapter::Storage.store(s3_file_path, @csv_files_processing_info.to_json, S3_CONFIG[:bucket])
        end

        private

        def read_data_from_s3(business_object)
          s3_file_path = CO_RECORDS_EXPORT_PATH_CLOUD % {
            src_account_id: source_account_id,
            trg_account_id: target_account_id,
            workspace_api_name: business_object.workspace.api_name,
            api_name: business_object.api_name
          } + '.zip'

          CloudAdapter::Storage.download_object_to_disk(s3_file_path, S3_CONFIG[:bucket], path_info[:zip_file_path])

          unzip_file
        end

        def unzip_file
          Zip::File.open(path_info[:zip_file_path]) do |zip_file|
            zip_file.each do |file|
              file_path = File.join(folder_path, file.name)
              FileUtils.mkdir_p(File.dirname(file_path))
              zip_file.extract(file, file_path) unless File.exist?(file_path)
            end
          end
        end

        def create_csv_file
          FileUtils.rm_rf(path_info[:csv_file_path]) if File.exist?(path_info[:csv_file_path])
          CSV.open(path_info[:csv_file_path], 'wb')
        end

        def store_batch_csv_in_s3(business_object, csv_processing_path)
          file_name = "#{DateTime.now.strftime('%Q')}.csv"
          s3_file_path = "#{csv_processing_path}/#{file_name}"
          CloudAdapter::Storage.store(s3_file_path, File.read(path_info[:csv_file_path]), S3_CONFIG[:bucket])

          @csv_files_processing_info[:csvs] ||= {}
          @csv_files_processing_info[:csvs][business_object.lego_entity_id] ||= []
          @csv_files_processing_info[:csvs][business_object.lego_entity_id] << {
            file_name: file_name,
            status: 'QUEUED',
            ts: DateTime.now.strftime('%Q').to_i,
            responses: [],
          }
        end

        def execute_lego_upsert_api(business_object)
          begin
            headers = Lego::LegoEntity.safe_send(:request_headers)
            payload = { file: File.open(path_info[:csv_file_path]) }
            api_url = LEGO_CONFIG["lego_url"] + "/#{business_object.lego_entity_id}/records/upsert"
            response = RestClient.post(api_url, payload, headers)
            res_data = JSON.parse(response.body)
            upsert_job_info[business_object.lego_entity_id] = res_data['job_id']
            payload[:file].close
            Rails.logger.info("#{business_object.id}-#{business_object.title} Lego Upsert API response: #{res_data.inspect}")
          rescue => e
            Rails.logger.info("#{business_object.id}-#{business_object.title} Exception while execution Lego Upsert API #{e.message}")
          end
        end

        def resolve_entity_records(dr_meta, entity_records, business_object, relationship_field_entity_hash = {})
          dr_meta.keys.each do |field_name|
            next if dr_meta.dig(field_name, :skip)
            next unless dr_meta.dig(field_name, :mod).present? || relationship_field_entity_hash.key?(field_name)
            field_values = entity_records.map do |record|
              record.symbolize_keys!
              record[field_name]
            end
            mapper_info = relationship_field_entity_hash.key?(field_name) ? fetch_lego_ids(field_values, relationship_field_entity_hash[field_name]) : fetch_id_api_name_mapper(field_name, field_values, business_object, dr_meta[field_name])
            entity_records.each do |record|
              next if mapper_info[record[field_name].to_s].blank?
              record[field_name] = mapper_info[record[field_name].to_s].to_s
              record[field_name] = record[field_name].to_i if dr_meta[field_name][:number] && record[field_name].present?
            end
          end
          entity_records
        end

        def fetch_id_api_name_mapper(field_name, field_values, business_object, field_meta)
          result = if field_meta[:item_field]
            item_field = find_item_field(field_meta)
            return {} if item_field.blank?

            choices = item_field.choices.select { |choice| choice.api_name.in?(field_values) }
            choices.collect { |choice| [choice.api_name, choice.id] }.to_h
          elsif field_meta[:field_type].eql?('nested_field') || field_meta[:field_type].eql?('custom_dropdown')
            (@choice_hash[field_name.to_s].presence || {}).slice(*field_values.collect(&:to_s))
          else
            fetch_by = field_meta[:fetch_by] || :id
            query_hsh = {
              api_name: field_values,
              account_id: Account.current.id
            }
            query_hsh[:custom_field_type] = field_meta[:model_class] if field_meta[:mod].eql?('Itil::Status')
            model_obj = Object.const_get(field_meta[:mod]).new
            query_hsh[:workspace_id] = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, business_object.workspace_id] if model_obj.respond_to?(:workspace_id) && !field_meta[:reader_name].eql?('cabs')
            Object.const_get(field_meta[:mod]).where(query_hsh).pluck(:api_name, fetch_by).to_h
          end
          result.stringify_keys
        end

        def create_import_folders
          FileUtils.mkdir_p folder_path
          FileUtils.mkdir_p folder_path + '/zip'
          FileUtils.mkdir_p folder_path + '/csv'
        end

        def set_display_id_in_redis(src_acc_entity_id, trg_acc_entity_id)
          if src_acc_entity_id.blank?
            Rails.logger.info("Entity Id is Missing #{api_name_lego_entiy_hsh.inspect} trg_acc_entity_id: #{trg_acc_entity_id}")
            return
          end
          src_bo_redis_dis_key = Redis::RedisKeys.key(:bo_latest_rec_display_id, source_account_id) + "_#{src_acc_entity_id}"
          trg_bo_redis_dis_key = Redis::RedisKeys.key(:bo_latest_rec_display_id, target_account_id) + "_#{trg_acc_entity_id}"
          BaseRedis.set_key(trg_bo_redis_dis_key, BaseRedis.get_key(src_bo_redis_dis_key).to_i)
        end

        def mandate_fields(lego_entity, mandatory_relationship_fields)
          lego_entity.fields.each { |field| field.required = true if mandatory_relationship_fields.include?(field.name) }
          Rails.logger.error "Lego validation failed- #{lego_entity.errors.inspect}" unless lego_entity.save
        end

        def unmandate_fields(lego_entity, bo_id, mandatory_relationship_fields)
          return unless Account.current.co_lookup_field_type?
          lego_entity.fields.each do |field|
            next unless field.type.eql?(FIELD_TYPES[:relationship]) && field.field_options.key?('custom_object_id')
            relationship_fields[bo_id] << field.name
            next unless field.required
            field.required = false
            mandatory_relationship_fields[bo_id] << field.name
          end
          Rails.logger.error "Lego validation failed- #{lego_entity.errors.inspect}" unless lego_entity.save
        end

        def update_all_records(business_object)
          begin
            read_data_from_s3(business_object)
            dr_meta = bo_fields_meta(business_object)
            file = File.open(path_info[:records_file_path], 'r')

            csv_headers = CSV_UPSERT_HEADERS + dr_meta.keys.map(&:to_s)
            snid = 0
            csv = create_csv_file
            csv << csv_headers

            file.each_line do |line|
              entity_records = JSON.parse(line)
              relationship_field_entity_hash = fetch_lookup_entity_mapper(business_object)
              resolve_entity_records(dr_meta, entity_records, business_object, relationship_field_entity_hash)
              lego_display_ids = entity_records.map { |record| record[:bo_display_id] }
              lego_record_id_mapper = fetch_lego_ids(lego_display_ids, business_object.lego_entity_id)

              snid = write_records_to_csv(csv, entity_records, csv_headers, snid, business_object.id, lego_record_id_mapper)

              if snid.eql?(@upsert_max)
                snid = 0
                csv.close
                store_batch_csv_in_s3(business_object, @csv_files_processing_s3_paths[:s3_csv_processing_pass1])
                csv = create_csv_file
                csv << csv_headers
              end
            end

            if snid < @upsert_max && csv.present?
              csv.close
              (snid != 0) && store_batch_csv_in_s3(business_object, @csv_files_processing_s3_paths[:s3_csv_processing_pass1])
            end
          rescue => e
            ::Utils::TaggedLogger.info("exception message = #{e.message}", 'CoRecordsCsvWorker', @import_uid)
            ::Utils::TaggedLogger.info("exception backtrace = #{e.backtrace}", 'CoRecordsCsvWorker', @import_uid)
          ensure
            FileUtils.rm_rf(folder_path)
            create_import_folders
          end
        end

        def write_records_to_csv(csv, entity_records, csv_headers, snid, bo_id, lego_record_id_mapper = {})
          entity_records.each do |record|
            csv_record = []
            csv_headers.each do |header|
              record[header.to_sym] = '' if relationship_fields[bo_id].include?(header) && lego_record_id_mapper.blank? # make blank during record create only
              csv_record << (header.eql?('SNID') ? snid += 1 : header.eql?('Record_ID') ? lego_record_id_mapper[record[:bo_display_id].to_s] : record[header.to_sym])
            end
            csv << csv_record
          end
          snid
        end

        def upsert_job_statuses
          begin
            headers = Lego::LegoEntity.safe_send(:request_headers)
            upsert_job_status = true
            upsert_job_info.each do |bo_entity_id, job_id|
              api_url = LEGO_CONFIG["lego_url"] + "/#{bo_entity_id}/records/upserts/#{job_id}/status?service.name=#{LEGO_CONFIG['product_name']}"
              response = RestClient.get(api_url, headers)
              Rails.logger.info("Upsert job status - #{bo_entity_id} - status - #{JSON.parse(response.body)['status']}")
              upsert_job_status = JSON.parse(response.body)['status'].eql?('COMPLETED') && upsert_job_status
            end
            upsert_job_status
          rescue => e
            Rails.logger.info("Exception while getting Lego Upsert job status #{e.message} - #{e.backtrace}")
          end
        end
      end
    end
  end
end
# rubocop:enable all
# :nocov:
