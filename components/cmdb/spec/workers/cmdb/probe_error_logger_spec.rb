# frozen_string_literal: true
require_relative '../../spec_helper'

describe Cmdb::ProbeErrorLogger do
  include Cmdb::DiscoveryHelper

  before_all do
    @probe = get_probe(true)
    @device_errors_content = { devices: [{ 'name' => 'SCCM', 'dns_name' => 'SCCM', 'ip_address' => '192.168.5.123', 'last_scan_status' => 101, 'error_code' => 'x000heaxx', 'error_trace' => 'DeviceScan - 192.168.5.240 ========================== Info	The Device 192.168.5.240 has filtered the port 22 Info	The Device 192.168.5.240 has filtered the port 135 Info	The Device 192.168.5.240 has filtered the port 445' }] }
    @agent_tasks_content = { agent_tasks: [{ 'operation_type' => 1, 'operation_status' => 2, 'scan_technique' => 1, 'start_time' => '', 'end_time' => '', 'count_total' => '100', 'count_success' => '100', 'count_failure' => '0' }] }
  end

  it 'should log device errors if device errors are uploaded' do
    allow(CloudAdapter::Storage).to(receive(:read).and_return(@device_errors_content.to_json))
    expect_any_instance_of(Cmdb::ProbeErrorLogger).not_to receive(:log_agent_tasks)
    expect(FsLogger.instance(:probe_scan)).to receive(:info).with(device_errors_log_text(@device_errors_content, @probe.id))
    Cmdb::ProbeErrorLogger.new.perform({ probe_id: @probe.id, device_error_logs: true, agent_task_logs: false })
  end

  it 'should log agent tasks if agent tasks are uploaded' do
    allow(CloudAdapter::Storage).to(receive(:read).and_return(@agent_tasks_content.to_json))
    expect_any_instance_of(Cmdb::ProbeErrorLogger).not_to receive(:log_device_errors)
    expect(FsLogger.instance(:probe_scan)).to receive(:info).with(agent_tasks_log_text(@agent_tasks_content, @probe.id))
    Cmdb::ProbeErrorLogger.new.perform({ probe_id: @probe.id, device_error_logs: false, agent_task_logs: true })
  end

  it 'should log unknown exceptions during log process' do
    allow(CloudAdapter::Storage).to(receive(:read).and_return(@agent_tasks_content.to_json))
    allow(FsLogger).to(receive(:probe_scan)).and_raise(StandardError)
    expect(Rails.logger).to receive(:error)
    Cmdb::ProbeErrorLogger.new.perform({ probe_id: @probe.id, device_error_logs: false, agent_task_logs: true })
  end

  it 'should log if device errors file is not present in s3' do
    allow(CloudAdapter::Storage).to(receive(:read).and_raise(StandardError))
    error_msg = "ProbeErrorLogger: File not present in S3 for account: #{Account.current.id}, probe: #{@probe.id}, file_name: #{Cmdb::Discovery::Constants::PROBE_LOG_FILES[:device_errors]}"
    expect(Rails.logger).to receive(:error).with(error_msg)
    Cmdb::ProbeErrorLogger.new.perform({ probe_id: @probe.id, device_error_logs: true, agent_task_logs: false })
  end

  it 'should log if agent tasks file is not present in s3' do
    allow(CloudAdapter::Storage).to(receive(:read).and_raise(StandardError))
    error_msg = "ProbeErrorLogger: File not present in S3 for account: #{Account.current.id}, probe: #{@probe.id}, file_name: #{Cmdb::Discovery::Constants::PROBE_LOG_FILES[:agent_tasks]}"
    expect(Rails.logger).to receive(:error).with(error_msg)
    Cmdb::ProbeErrorLogger.new.perform({ probe_id: @probe.id, device_error_logs: false, agent_task_logs: true })
  end

  it 'should remove files from S3 after successful logging' do
    allow(CloudAdapter::Storage).to(receive(:read).and_return(@device_errors_content.to_json))
    expect_any_instance_of(Cmdb::ProbeErrorLogger).to receive(:remove_from_s3).with(Cmdb::Discovery::Constants::PROBE_LOG_FILES[:device_errors])
    Cmdb::ProbeErrorLogger.new.perform({ probe_id: @probe.id, device_error_logs: true, agent_task_logs: false })
  end

  it 'should escap new lines with semicolons' do
    log_content = { devices: [{ 'name' => 'SCCM', 'dns_name' => 'SCCM', 'ip_address' => '192.168.5.123', 'last_scan_status' => 101, 'error_code' => 'x000heaxx', 'error_trace' => 'DeviceScan - 192.168.5.240
      ==========================
      Info	The Device 192.168.5.240 has filtered the port 22
      Info	The Device 192.168.5.240 has filtered the port 135
      Info	The Device 192.168.5.240 has filtered the port 445' }] }
    allow(CloudAdapter::Storage).to(receive(:read).and_return(log_content.to_json))
    expect_any_instance_of(Cmdb::ProbeErrorLogger).not_to receive(:log_agent_tasks)
    expect(FsLogger.instance(:probe_scan)).to receive(:info).with(device_errors_log_text(log_content, @probe.id))
    Cmdb::ProbeErrorLogger.new.perform({ probe_id: @probe.id, device_error_logs: true, agent_task_logs: false })
  end
end
