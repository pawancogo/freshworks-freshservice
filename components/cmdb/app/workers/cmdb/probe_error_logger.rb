# frozen_string_literal: true
module Cmdb
  class ProbeErrorLogger < BaseWorker
    sidekiq_options queue: :probe_log_sync
    attr_reader :probe_id

    def perform(args)
      @probe_id = args[:probe_id]
      %i(device_error_logs agent_task_logs).each do |prop|
        next unless args[prop]
        log_type = prop.to_s.split('_')[0..-2].join('_') + 's'
        file_name = Cmdb::Discovery::Constants::PROBE_LOG_FILES[log_type.to_sym]
        safe_send("log_#{log_type}", read_from_s3(file_name))
        remove_from_s3(file_name)
      end
    rescue => e
      Rails.logger.error "ProbeErrorLogger: Unknown exception for account: #{Account.current.id}, probe: #{probe_id}, error: #{e.message}, trace: #{e.backtrace.join('\n')}"
    end

    private

    def log_device_errors(payload)
      payload[:devices].each do |device|
        device_data = {}
        %i(name dns_name ip_address last_scan_time last_successful_audit_time scan_mode).each do |prop|
          device_data[prop] = device[prop]
        end
        FsLogger.probe_scan("account_id:#{Account.current.id}, probe_id:#{probe_id}, type:'device', last_scan_status_code:#{device[:last_scan_status]}, error_code:#{device[:error_code]}, device_data:#{device_data.to_json}, error_trace:#{device[:error_trace].gsub(/\n/, ';')}")
      end
    end

    def log_agent_tasks(payload)
      payload[:agent_tasks].each do |task|
        agent_task_data = {}
        %i(operation_status operation_type count_total count_success count_failure scan_technique created_time).each do |prop|
          agent_task_data[prop] = task[prop]
        end
        FsLogger.probe_scan("account_id:#{Account.current.id}, probe_id:#{probe_id}, type:'agent_task', at_start_time:#{task[:start_time]}, at_end_time:#{task[:end_time]}, agent_task_data:#{agent_task_data.to_json}")
      end
    end

    def read_from_s3(file_name)
      file_path = "#{Cmdb::Discovery::Constants::PROBE_LOG_DUMP_FOLDER}/#{Account.current.id}/#{probe_id}/#{file_name}"
      file_data = JSON.parse(CloudAdapter::Storage.read(file_path, S3_CONFIG[:assets_discovery_bucket])).deep_symbolize_keys! rescue {}
      log_file_not_present(file_name) if file_data.blank?
      file_data
    end

    def remove_from_s3(file_name)
      file_path = "#{Cmdb::Discovery::Constants::PROBE_LOG_DUMP_FOLDER}/#{Account.current.id}/#{probe_id}/#{file_name}"
      CloudAdapter::Storage.delete(file_path, S3_CONFIG[:assets_discovery_bucket])
    end

    def log_file_not_present(file_name)
      Rails.logger.error "ProbeErrorLogger: File not present in S3 for account: #{Account.current.id}, probe: #{probe_id}, file_name: #{file_name}"
    end
  end
end
