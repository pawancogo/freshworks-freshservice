# frozen_string_literal: true
require_relative '../../spec_helper'

describe Cmdb::ProbeCrashReport do
  include Cmdb::DiscoveryHelper

  before_all do
    @reports_user = add_new_user(@account)
    @probe = get_probe(true)
    config = @probe.reports_configuration || {}
    config[:send_error_report] = { is_enabled: true }
    config[:reports_user_ids] = [@reports_user.id]
    @probe.update(reports_configuration: config)
    @crash_params = { 'Exception' => 'message = System.Data.SQLite.SQLiteException (0x800007AF): database is locked', 'ComputerName' => Faker::Name.name, 'OSName' => 'Microsoft Windows 10 Enterprise', 'OSLanguage' => 'English (United States)', 'Processor' => 'Intel(R) Core(TM) i7-6820HQ CPU @ 2.70GHz', 'RAMMemory' => '8589934592', 'SystemType' => '64-bit', 'SerialNumber' => "SERI#{rand(1..100)}AL", 'probe' => {} }
  end

  it 'should not invoke crash report mail if the given probe ID is invalid' do
    invalid_id = @account.probes.last&.id + 10
    expect_any_instance_of(Cmdb::ProbeMailer).to receive(:crash_report).never.and_return(nil)
    Cmdb::ProbeCrashReport.new.perform({ account_id: @account.id, probe_id: invalid_id, crash_params: @crash_params })
  end

  it 'should trigger ProbeMailer to send crash report mail' do
    allow_any_instance_of(Cmdb::ProbeMailer).to receive(:crash_report).and_return(true)
    expect_any_instance_of(Cmdb::ProbeMailer).to receive(:crash_report).at_least(:once)
    Cmdb::ProbeCrashReport.new.perform({ account_id: @account.id, probe_id: @probe.id, crash_params: @crash_params })
  end
end
