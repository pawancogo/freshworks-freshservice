# frozen_string_literal: true

module InstanceManagement
  module Core
    module Helpers
      module StorageHelper
        LOCAL_FOLDER_PATH = Rails.root.join('tmp').join('config_set_data')

        INDEX_FILE_HEADERS = %w(workspace_api_name module_type entity_api_name title entity_type)

        CSV_BATCH_SIZE = 250

        def store_module_data(config_set_item, model_hash)
          path = "#{config_set_item.config_set.export_path}/#{config_set_item.workspace_api_name}/#{config_set_item.module_type}/#{config_set_item.entity_api_name}.json"
          (Rails.env.development? || Rails.env.test?) ? write_local(path, model_hash.to_json) :
          CloudAdapter::Storage.store(path, model_hash.to_json, S3_CONFIG[:bucket])
        end

        def store_module_data_local(config_set_item, model_hash, is_remote = false, unique_file_string = nil)
          base_path = [config_set_item.config_set.export_path, unique_file_string, config_set_item.workspace_api_name].compact.join('/')
          base_path = base_path + '/remote' if is_remote
          path = "#{base_path}/#{config_set_item.module_type}/#{config_set_item.entity_api_name}.json"
          Rails.logger.info "=> config set item id: #{config_set_item.id} :: json file path:: #{path}"
          path = path.delete(::InstanceManagementConcerns::ApiNameGenerator::NULL_BYTE_STRING) # to-do: need to removed once api name is corrected
          write_local(path, model_hash.to_json)
        end

        def store_config_set_index(config_set)
          csv_file_path = "#{config_set.export_path}/index.csv"
          local_csv_file_path = LOCAL_FOLDER_PATH.join(csv_file_path).to_s
          write_local(local_csv_file_path, '')

          CSV.open(local_csv_file_path, 'w', write_headers: true, headers: INDEX_FILE_HEADERS) do |csv|
            config_set.config_set_items.find_each do |config_set_item|
              csv << [
                config_set_item.workspace_api_name,
                config_set_item.module_type,
                config_set_item.entity_api_name,
                config_set_item.title,
                config_set_item.entity_type
              ]
            end
          end

          CloudAdapter::Storage.store(csv_file_path, File.read(local_csv_file_path), S3_CONFIG[:bucket])
        end

        def find_each_items_from_index_csv(index_csv_path, &block)
          local_index_csv_path = LOCAL_FOLDER_PATH.join(index_csv_path).to_s
          FileUtils.mkdir_p(File.dirname(local_index_csv_path))
          Rails.logger.info "find each items from path #{local_index_csv_path} and s3 bucket #{S3_CONFIG[:bucket]}"
          Rails.logger.info "index_csv_path is #{index_csv_path}"
          CloudAdapter::Storage.get_object(index_csv_path, S3_CONFIG[:bucket]).get(response_target: local_index_csv_path)
          enumerator = Enumerator.new do |yielder|
            batch = []
            CSV.foreach(local_index_csv_path, headers: true, header_converters: :symbol) do |row|
              batch << row.to_h
              if batch.size == CSV_BATCH_SIZE
                yielder << batch
                batch = []
              end
            end
            yielder << batch unless batch.empty?
          end
          # Process the data in batches using the enumerator
          enumerator.each do |batch|
            block.call(batch)
          end
        end

        def fetch_config_set_index(config_set_path)
          index_file_path = "#{config_set_path}/index.json"
          # (Rails.env.development? || Rails.env.test?) ? read_local(index_file_path) :
          CloudAdapter::Storage.get_object(index_file_path, S3_CONFIG[:bucket]).get.body.read
        end

        def fetch_config_set_module_hash(config_set_item, remote_module = false)
          base_path = "#{config_set_item.config_set.export_path}/#{config_set_item.workspace_api_name}" + (remote_module ? '/remote' : '')
          module_hash_path = "#{base_path}/#{config_set_item.module_type}/#{config_set_item.entity_api_name}.json"
          (Rails.env.development? || Rails.env.test?) ? read_local(module_hash_path) :
          CloudAdapter::Storage.get_object(module_hash_path, S3_CONFIG[:bucket]).get.body.read
        end

        def fetch_config_set_module_hash_local(config_set_item, remote_module = false)
          base_path = "#{config_set_item.config_set.path}/#{config_set_item.workspace_api_name}" + (remote_module ? '/remote' : '')
          module_hash_path = "#{base_path}/#{config_set_item.module_type}/#{config_set_item.entity_api_name}.json"
          module_hash_path = module_hash_path.delete(::InstanceManagementConcerns::ApiNameGenerator::NULL_BYTE_STRING) # to-do: need to removed once api name is corrected
          read_local(module_hash_path)
        end

        def config_set_index_exist?(config_set_path)
          path = index_file_path(config_set_path)
          Rails.env.development? ? file_exist_local?(path) : CloudAdapter::Storage.exists?(path, S3_CONFIG[:bucket])
        end

        def index_file_path(config_set_path)
          "#{config_set_path}/index.json"
        end

        def compress_and_store_dump(config_set, unique_file_string = '')
          folder_path = LOCAL_FOLDER_PATH.join(config_set.export_path)
          folder_path = folder_path.join(unique_file_string) if unique_file_string.present?

          FileUtils.mkdir_p(folder_path)
          compress_file_name = unique_file_string.present? ? "data-#{unique_file_string}.tar.gz" : 'data.tar.gz'
          Rails.logger.info "Compressing folder: #{folder_path} :: file name: #{compress_file_name}"
          zip_file_path = "#{folder_path}/#{compress_file_name}"
          remote_zip_file_path = "#{config_set.export_path}/#{compress_file_name}"
          compress_folder(folder_path, zip_file_path)
          zip_file = File.open(zip_file_path)
          Rails.logger.info "Storing zip file :: S3 path: #{remote_zip_file_path} :::: local path: #{zip_file_path}"
          CloudAdapter::Storage.store(remote_zip_file_path, zip_file, S3_CONFIG[:bucket])
          # FileUtils.rm_rf(folder_path)
          Dir.glob(File.join(folder_path, "*")).each do |file|
            File.delete(file) if File.file?(file)
          end
        end

        def download_dump_and_extract(config_set)
          folder_path = LOCAL_FOLDER_PATH.join(config_set.path)
          FileUtils.mkdir_p(folder_path)
          zip_file_path = "#{folder_path}/data.tar.gz"
          remote_zip_file_path = "#{config_set.path}/data.tar.gz"
          CloudAdapter::Storage.get_object(remote_zip_file_path, S3_CONFIG[:bucket]).get(response_target: zip_file_path)
          extract_zip_file(zip_file_path, folder_path)
        end

        def download_bulk_dump_and_extract(config_set)
          Rails.logger.info "Downloading bulk dump for config_set: #{config_set.id}"
          config_set_path = config_set.path
          local_folder_path = LOCAL_FOLDER_PATH.join(config_set_path)
          FileUtils.mkdir_p(local_folder_path)

          CloudAdapter::Storage.find_with_prefix(config_set_path, S3_CONFIG[:bucket]).each do |file|
            Rails.logger.info "Downloading file: #{file.key}"
            next unless file.key.end_with?('.tar.gz')

            local_file_path = LOCAL_FOLDER_PATH.join(file.key).to_s
            CloudAdapter::Storage.get_object(file.key, S3_CONFIG[:bucket]).get(response_target: local_file_path)
            extract_zip_file(local_file_path, local_folder_path)
          end
          Rails.logger.info "Extracted all files from #{config_set_path} to #{local_folder_path}"
        end

        def move_files_to_global_pod(config_set)
          Rails.logger.info "Downloading bulk dump for config_set: #{config_set.id}"
          config_set_path = config_set.export_path
          local_folder_path = LOCAL_FOLDER_PATH.join(config_set_path)
          FileUtils.mkdir_p(local_folder_path)

          CloudAdapter::Storage.find_with_prefix(config_set_path, S3_CONFIG[:bucket]).each do |file|
            Rails.logger.info "Downloading file: #{file.key}"

            local_file_path = LOCAL_FOLDER_PATH.join(file.key).to_s
            # Ensure the directory structure exists for the file
            FileUtils.mkdir_p(File.dirname(local_file_path))
            CloudAdapter::Storage.get_object(file.key, S3_CONFIG[:bucket]).get(response_target: local_file_path)

            Rails.logger.info "Uploading file: #{local_file_path}"
            file_name = file.key.split('/').last
            destination_content_path = "#{SandboxConfig[Rails.env]["dump_folder"]}/config_set_data/#{config_set.account_id}/config_set/#{config_set.id}/#{file_name}"
            # Need to store this commonly in US bucket
            CloudAdapter::Storage.store(destination_content_path, File.open(local_file_path), S3_CONFIG[:common_us_bucket], {region: PodConfig["GLOBAL_REGION"]})
          end
          Rails.logger.info "Uploaded in global region"
        end

        def move_files_to_local_pod(config_set)
          Rails.logger.info "Downloading bulk dump for config_set: #{config_set.id}"
          config_set_path = "#{SandboxConfig[Rails.env]["dump_folder"]}/config_set_data/#{config_set.account_id}/config_set/#{config_set.id}"
          local_folder_path = LOCAL_FOLDER_PATH.join(config_set.account_id.to_s)
          FileUtils.mkdir_p(local_folder_path)

          CloudAdapter::Storage.find_with_prefix(config_set_path, S3_CONFIG[:common_us_bucket], { region: PodConfig["GLOBAL_REGION"] }).each do |file|
            Rails.logger.info "Downloading file: #{file.key}"

            local_file_path = LOCAL_FOLDER_PATH.join(file.key).to_s
            # Ensure the directory structure exists for the file
            FileUtils.mkdir_p(File.dirname(local_file_path))
            CloudAdapter::Storage.get_object(file.key, S3_CONFIG[:common_us_bucket], { region: PodConfig["GLOBAL_REGION"] }).get(response_target: local_file_path)

            Rails.logger.info "Uploading file: #{local_file_path}"
            file_name = file.key.split('/').last
            destination_content_path = "#{config_set.export_path}/#{file_name}"
            # Need to store this local pod for access
            CloudAdapter::Storage.store(destination_content_path, File.open(local_file_path), S3_CONFIG[:bucket])
          end
          Rails.logger.info "Uploaded in local region"
        end

        def cleanup_dump_files(config_set)
          folder_path = LOCAL_FOLDER_PATH.join(config_set.export_path)
          FileUtils.rm_rf(folder_path)
        end

        # Local file helpers

        def write_local(path, file_content)
          path = LOCAL_FOLDER_PATH.join(path)
          FileUtils.mkdir_p(Pathname(path).dirname)
          File.open(path, 'w') { |file| file.write(file_content) }
        end

        def read_local(path)
          File.open(LOCAL_FOLDER_PATH.join(path)).read
        end

        def file_exist_local?(path)
          path = LOCAL_FOLDER_PATH.join(path)
          File.exist?(path)
        end

        private

        def compress_folder(folder_path, output_file)
          sanitized_output_file = Shellwords.escape(output_file)
          sanitized_folder_path = Shellwords.escape(folder_path)
          command = ['tar', '-cvzf', sanitized_output_file, '-C', sanitized_folder_path, '.']
          Open3.capture3(*command)
        end

        def extract_zip_file(zip_file_path, output_folder)
          sanitized_zip_file_path = Shellwords.escape(zip_file_path)
          sanitized_output_folder = Shellwords.escape(output_folder)
          Open3.capture3('tar', '-xvzf', sanitized_zip_file_path, '-C', sanitized_output_folder)
        end
      end
    end
  end
end
