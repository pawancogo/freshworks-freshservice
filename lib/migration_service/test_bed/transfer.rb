# frozen_string_literal: true
require 'open-uri'

module MigrationService
  module TestBed
    class Transfer
      LOCAL_FOLDER_PATH = Rails.root.join('tmp/test_bed_data')

      def initialize(config)
        @config_set_path   = LOCAL_FOLDER_PATH.join(config[:config_set_info][:config_set_path])
        @data_url          = config[:presigned_url_for_data]
        @index_url         = config[:presigned_url_for_index]
        @co_url            = config[:presigned_url_for_co]
        @remote_data_path  = config[:remote_zip_file_path]
        @remote_index_path = config[:index_csv_path]
        @bucket            = S3_CONFIG[:bucket]
        @source_account_id = config[:source_account_id]
        @target_account_id = config[:target_account_id]
      end

      def transfer!
        ensure_target_directory

        data_local  = download_file(@data_url,  local_path(@remote_data_path))
        index_local = download_file(@index_url, local_path(@remote_index_path))
        co_local = download_file(@co_url, LOCAL_FOLDER_PATH.join(MigrationService::TestBed::CoRecordsExporter::CO_RECORDS_EXPORT_PRESIGNED_PATH % {
         src_account_id: @source_account_id,
         trg_account_id: @target_account_id
        }))

        upload_index(index_local)
        upload_data(data_local)
        upload_co_info(co_local)
      end

      private

      def ensure_target_directory
        FileUtils.mkdir_p(@config_set_path)
        FileUtils.mkdir_p(File.dirname(LOCAL_FOLDER_PATH.join(MigrationService::TestBed::CoRecordsExporter::CO_RECORDS_EXPORT_PRESIGNED_PATH % {
         src_account_id: @source_account_id,
         trg_account_id: @target_account_id
        })))
      end

      def local_path(remote_path)
        File.join(@config_set_path, File.basename(remote_path))
      end

      def download_file(url, destination)
        begin
          URI.parse(url).open("User-Agent" => "Rails/#{Rails.version}") do |remote_file|
            File.open(destination, "wb") do |local_file|
              IO.copy_stream(remote_file, local_file)
            end
          end
          Rails.logger.info "Downloaded #{url} → #{destination}"
          destination
        rescue => e
          raise "Failed to download #{url}: #{e.message}"
        end
      end

      def upload_index(local_csv_path)
        content = File.read(local_csv_path)
        CloudAdapter::Storage.store(@remote_index_path, content, @bucket)
        Rails.logger.info "Uploaded index.csv → s3://#{@bucket}/#{@remote_index_path}"
      end

      def upload_data(local_zip_path)
        File.open(local_zip_path, "rb") do |zip_file|
          CloudAdapter::Storage.store(@remote_data_path, zip_file, @bucket)
        end
        Rails.logger.info "Uploaded data.tar.gz → s3://#{@bucket}/#{@remote_data_path}"
      end

      def upload_co_info(co_local_path)
        co_exported_info = YAML.load_file(co_local_path)

        zip_file_dest = LOCAL_FOLDER_PATH.join(MigrationService::TestBed::CoRecordsExporter::CO_RECORDS_EXPORT_ZIP_FILE_PATH % {
         src_account_id: @source_account_id,
         trg_account_id: @target_account_id
        })

        co_exported_info.each do |ws_api_name, bo_records_url|
          bo_records_url.each do |bo_api_name, url|
            export_path = InstanceManagement::Modules::Helpers::BusinessObjectsHelper::CO_RECORDS_EXPORT_PATH_CLOUD % {
              src_account_id: @source_account_id,
              trg_account_id: @target_account_id,
              workspace_api_name: ws_api_name,
              api_name: bo_api_name
            } + '.zip'

            download_file(url, zip_file_dest)

            s3_object = CloudAdapter::Storage.get_object(export_path, S3_CONFIG[:bucket])
            s3_object.upload_file(zip_file_dest, multipart_threshold: 5 * 1024 * 1024)
          end
        end
      end
    end
  end
end
