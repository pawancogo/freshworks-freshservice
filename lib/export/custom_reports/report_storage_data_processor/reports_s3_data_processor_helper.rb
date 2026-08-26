# frozen_string_literal: true
class Export::CustomReports::ReportStorageDataProcessor::ReportsS3DataProcessorHelper
  def initialize(s3_storage_only = false)
    @s3_manager = Export::CustomReports::Helpers::S3ApiHelper
    @s3_storage_only = s3_storage_only
  end

  def push_data_to_s3(data)
    %i[custom_reports default_reports].each do |key|
      next if data[:success_data][key].blank? && data[:failure_data][key].blank?
      success_path = get_success_dir(key.to_s)
      failure_path = get_failure_dir(key.to_s)
      Rails.logger.info("data to be pushed to S3: #{data}")
      s3_manager.put_data(data[:success_data][key], success_path, Export::CustomReports::Constants::S3Constants::COMMON_FILE_NAME, s3_storage_only)
      s3_manager.put_data(data[:failure_data][key], failure_path, Export::CustomReports::Constants::S3Constants::COMMON_FILE_NAME, s3_storage_only)
    end
  end

  protected

  attr_accessor :s3_manager, :s3_storage_only

  def split_success_and_failure(responses)
    raise 'method not implemented'
  end

  def get_success_dir(key)
    raise 'method not implemented'
  end

  def get_failure_dir(key)
    raise 'method not implemented'
  end
end
