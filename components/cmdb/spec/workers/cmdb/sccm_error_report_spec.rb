# frozen_string_literal: true
require_relative '../../spec_helper'

describe Cmdb::SccmErrorReport do
  include Cmdb::DiscoveryHelper

  before_all do
    @reports_user = add_new_user(@account)
    @probe = get_probe(true)
    config = HashWithIndifferentAccess.new()
    config[:send_error_report] = { is_enabled: true }
    config[:reports_user_ids] = [@reports_user.id]
    @probe.update(reports_configuration: config, configuration_type: 2)
  end

  it 'should not invoke sccm error report mail if the given probe ID is invalid' do
    invalid_id = @account.probes.last&.id + 10
    expect_any_instance_of(Cmdb::ProbeMailer).to receive(:sccm_error_report).never.and_return(nil)
    Cmdb::SccmErrorReport.new.perform({ account_id: @account.id, probe_id: invalid_id, errors: [{ errorCode: 1, errorMessage: 'invalid credentials'} ] })
  end

  context '#sccm_error_types' do
    before do
      allow_any_instance_of(Cmdb::ProbeMailer).to receive(:sccm_error_report).and_return(true)
    end

    it 'should trigger ProbeMailer to send sccm error report mail for configuration error' do
      config_errors = [{ errorCode: 0, table: 'VQ_COMPUTER_SYSTEMS', errorMessage: 'no attribute named `bios_uuid`'},
        { errorCode: 0, table: 'VQ_COMPUTER_SYSTEMS', errorMessage: 'no attribute named `mac_address`' }]
      expect_any_instance_of(Cmdb::ProbeMailer).to receive(:sccm_error_report).at_least(:once)
      Cmdb::SccmErrorReport.new.perform({ account_id: @account.id, probe_id: @probe.id, errors: config_errors })
    end

    it 'should trigger ProbeMailer to send sccm error report mail for authentication error' do
      expect_any_instance_of(Cmdb::ProbeMailer).to receive(:sccm_error_report).at_least(:once)
      Cmdb::SccmErrorReport.new.perform({ account_id: @account.id, probe_id: @probe.id, errors: [{ errorCode: 1, errorMessage: 'Invalid credentials' }] })
    end

    it 'should trigger ProbeMailer to send sccm error report mail for JSON structure error' do
      expect_any_instance_of(Cmdb::ProbeMailer).to receive(:sccm_error_report).at_least(:once)
      Cmdb::SccmErrorReport.new.perform({ account_id: @account.id, probe_id: @probe.id, errors: [{ errorCode: 2, errorMessage: 'You have error in your JSON structure' }] })
    end

    it 'should trigger ProbeMailer to send unknown error report mail for unknown error' do
      expect_any_instance_of(Cmdb::ProbeMailer).to receive(:sccm_error_report).at_least(:once)
      Cmdb::SccmErrorReport.new.perform({ account_id: @account.id, probe_id: @probe.id, errors: [{ errorCode: 3, errorMessage: 'Unknown exception' }] })
    end
  end
end
