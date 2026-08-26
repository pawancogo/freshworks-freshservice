# frozen_string_literal: true
require_relative '../../spec_helper'

describe Cmdb::ProbeInactiveReport do
  include Cmdb::DiscoveryHelper

  before_all do
    @reports_user = add_new_user(@account)
  end

  before do
    @probe = get_probe(true)
  end

  after do
    @probe.destroy
  end

  context '#should not invoke inactive report mail' do
    it 'if the inactive report is not enabled' do
      expect_any_instance_of(Cmdb::ProbeMailer).to receive(:inactive_report).never.and_return(true)
      Cmdb::ProbeInactiveReport.new.perform({ account_id: @account.id })
    end

    it 'if the probe status is other than active/enabled' do
      config = @probe.reports_configuration || {}
      config[:send_inactive_report] = { is_enabled: true }
      config[:reports_user_ids] = [@reports_user.id]
      @probe.update(reports_configuration: config, last_refreshed: Time.zone.now - 1.day, status: Itil::Probe::STATUS[:disabled])
      expect_any_instance_of(Cmdb::ProbeMailer).to receive(:inactive_report).never.and_return(true)
      Cmdb::ProbeInactiveReport.new.perform({ account_id: @account.id })
    end

    it 'if the probe version is less than 4.14.0' do
      config = @probe.reports_configuration || {}
      config[:send_inactive_report] = { is_enabled: true }
      config[:reports_user_ids] = [@reports_user.id]
      @probe.update(reports_configuration: config, last_refreshed: Time.zone.now - 1.day, version: '4.12.0')
      expect_any_instance_of(Cmdb::ProbeMailer).to receive(:inactive_report).never.and_return(true)
      Cmdb::ProbeInactiveReport.new.perform({ account_id: @account.id })
    end

    it 'if the probe inactiveness is within default wait time' do
      config = @probe.reports_configuration || {}
      config[:send_inactive_report] = { is_enabled: true }
      config[:reports_user_ids] = [@reports_user.id]
      @probe.update(reports_configuration: config, last_refreshed: Time.zone.now - 1.day, version: '4.14.0')
      expect_any_instance_of(Cmdb::ProbeMailer).to receive(:inactive_report).never.and_return(true)
      Cmdb::ProbeInactiveReport.new.perform({ account_id: @account.id })
    end
  end

  it 'should trigger ProbeMailer to send inactive report mail if inactive report is enabled' do
    config = @probe.reports_configuration || {}
    config[:send_inactive_report] = { is_enabled: true, report_days: 1 }
    config[:reports_user_ids] = [@reports_user.id]
    @probe.update(reports_configuration: config, last_refreshed: Time.zone.now - 2.days, version: '4.14.0')
    expect_any_instance_of(Cmdb::ProbeMailer).to receive(:inactive_report).at_least(:once)
    Cmdb::ProbeInactiveReport.new.perform({ account_id: @account.id })
  end

  it 'should set the probe status as inactive even if the report is not enabled' do
    @probe.update(last_refreshed: Time.zone.now - 3.days, version: '4.14.0', status: Itil::Probe::STATUS[:active])
    Cmdb::ProbeInactiveReport.new.perform({ account_id: @account.id })
    expect(@probe.reload.status).to be_eql(Itil::Probe::STATUS[:inactive])
  end

  it 'should log unexpected errors raised and provide uninterrupted execution' do
    @probe.update(last_refreshed: Time.zone.now - 2.days, version: '4.14.0')
    allow_any_instance_of(Itil::Probe).to receive(:update).and_raise(StandardError)
    error_msg = "ProbeInactiveReport: account: #{@account.id}, probe: #{@probe.id}, error: StandardError"
    expect(Rails.logger).to receive(:error).with(error_msg)
    Cmdb::ProbeInactiveReport.new.perform({ account_id: @account.id })
  end
end
