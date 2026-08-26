# frozen_string_literal: true
class Export::CustomReports::Helpers::S3ApiHelper
  class << self
    include Export::CustomReports::Constants::S3Constants
    def put_data(json_data, path = DEFAULT_FILE_PATH , filename = COMMON_FILE_NAME, s3_storage_only = false)
      begin
        raise 'migration file local storage disabled' if s3_storage_only
        file_path = generate_local_storage_path(path, filename)
        File.open(file_path , 'wb') do |f|
          f.write(JSON.dump(json_data))
        end unless s3_storage_only
      rescue => e
        Rails.logger.error("Error occurred while writing to file: #{e.message}")
      ensure
        write_to_s3(json_data, path, filename)
      end
    end

    def fetch_data(path = DEFAULT_FILE_PATH, filename = COMMON_FILE_NAME, s3_storage_only = false)
      file_path = generate_local_storage_path(path, filename, 'read')
      begin
        raise 'migration file local storage disabled' if s3_storage_only
        result_meta = JSON.parse(File.read(file_path, mode: 'rb')).deep_symbolize_keys!
      rescue => e
        Rails.logger.error("Unable to load from file directory: #{e.message}")
        result_meta = read_from_s3(path, filename)
      end
      result_meta
    end

    def remove_meta_dir(prefix, s3_storage_only = false)
      raise 'Error :: prefix cannot be empty' if prefix.blank?
      begin
        raise 'migration file local storage disabled' if s3_storage_only
        dir_path = "#{Rails.root}/tmp/export/#{S3_BUCKET_NAME}/#{prefix}"
        Rails.logger.info dir_path
        if File.directory?(dir_path)
          result = FileUtils.rm_r dir_path, { secure: true }
          raise 'Error :: Directory deletion failed'  unless result&.kind_of?(Array) && result[0] == dir_path
        end
      rescue => e
        raise "Error occurred while removing meta dir: #{e.message}"
      ensure
        CloudAdapter::Storage.batch_delete_with_prefix(prefix, S3_BUCKET_NAME)
      end
    end

    def s3_cr_schedule_directory_path
      "#{CR_MIGRATION_DIR}/#{Account.current.id.to_s}/#{SCHEDULE_DIRECTORY}"
    end

    def s3_cr_migration_success_path
      "#{CR_MIGRATION_DIR}/#{Account.current.id.to_s}/#{MIGRATION_SUCCESS_DIR}"
    end

    def s3_dr_migration_success_path
      "#{DR_MIGRATION_DIR}/#{Account.current.id.to_s}/#{MIGRATION_SUCCESS_DIR}"
    end

    def s3_cr_updation_success_path
      "#{CR_EDIT_DIR}/#{Account.current.id.to_s}/#{EDIT_SUCCESS_DIR}"
    end

    def s3_dr_updation_success_path
      "#{DR_EDIT_DIR}/#{Account.current.id.to_s}/#{EDIT_SUCCESS_DIR}"
    end

    def s3_cr_migration_failure_path
      "#{CR_MIGRATION_DIR}/#{Account.current.id.to_s}/#{MIGRATION_FAILURE_DIR}"
    end

    def s3_dr_migration_failure_path
      "#{DR_MIGRATION_DIR}/#{Account.current.id.to_s}/#{MIGRATION_FAILURE_DIR}"
    end

    def s3_cr_updation_failure_path
      "#{CR_EDIT_DIR}/#{Account.current.id.to_s}/#{EDIT_FAILURE_DIR}"
    end

    def s3_dr_updation_failure_path
      "#{DR_EDIT_DIR}/#{Account.current.id.to_s}/#{EDIT_FAILURE_DIR}"
    end

    private

    def generate_local_storage_path(path, filename, action = 'write')
      output_dir = "#{Rails.root}/tmp/export/#{S3_BUCKET_NAME}/#{path}"
      FileUtils.mkdir_p output_dir unless File.directory?(output_dir) and action == 'read'
      file_path(output_dir, filename)
    end

    def file_path(path, filename)
      "#{path}/#{filename}"
    end

    def write_to_s3(data, path, filename)
      begin
        CloudAdapter::Storage.store(file_path(path, filename), data.to_json, S3_BUCKET_NAME)
      rescue => e
        Rails.logger.error("Error occurred while loading data to s3: #{e.message}")
      end
    end

    def read_from_s3(path, filename)
      read_from_s3_path(file_path(path, filename), S3_BUCKET_NAME)
    end

    def read_from_s3_path(path, bucket)
      data = {}
      begin
        data = { s3_data: JSON.parse(CloudAdapter::Storage.read(path, bucket)) }.deep_symbolize_keys!
      rescue => e
        Rails.logger.error("Error occurred while loading data from s3: #{e.message}")
      end
      data[:s3_data] || {}
    end
  end
end
