# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Cmdb::ProbeMailer, type: :mailer do
  include Cmdb::DiscoveryHelper
  include Cmdb::CmdbTestHelper

  before do
    @mock_smtp = MockSMTP.new
    allow_any_instance_of(ActionMailer::Base).to receive(:set_smtp_settings).and_return(true) # this is to avoid ambiguity in the EmailHelper constant
    allow_any_instance_of(Mail::Message).to receive(:delivery_method).and_return(@mock_smtp)
    allow_any_instance_of(Cmdb::ProbeMailer).to receive(:make_header).and_return({})
    @probe = get_probe(true)
    @reports_user = add_new_user(@account)
    config = HashWithIndifferentAccess.new()
    config['reports_user_ids'] = [@reports_user.id]
    @probe.update(reports_configuration: config)
  end

  after do
    @mock_smtp.clear_mails
    @probe.destroy
    @reports_user.destroy
  end

  describe '#crash_report' do
    it 'should trigger mail for crash report' do
      args = {
        attachment: '{ "test": "test" }',
        account: @account,
        probe: @probe
      }
      Cmdb::ProbeMailer.crash_report(args).deliver_custom
      delivered_mail = @mock_smtp.delivered_mails.first
      expect(delivered_mail.to).to eql([@probe.report_recipients])
    end

    it 'should trigger mail for crash report with probe details' do
      location = create_location
      @probe.update({ location_id: location.id, ad_user_field_mapping_id: @account.ad_user_field_mappings.first&.id, managed_by: @account.users.first&.id })
      args = { account: @account, probe: @probe }
      Cmdb::ProbeMailer.crash_report(args).deliver_custom
      delivered_mail = @mock_smtp.delivered_mails.first
      mail_content = delivered_mail.body.to_json
      expect(mail_content.include?(@probe.location&.name)).to be_truthy
      expect(delivered_mail.to).to eql([@probe.report_recipients])
      location.destroy
    end

    it 'should replace empty values with -- in probe details' do
      args = { account: @account, probe: @probe }
      Cmdb::ProbeMailer.crash_report(args).deliver_custom
      delivered_mail = @mock_smtp.delivered_mails.first
      mail_content = delivered_mail.body.to_json
      expect(mail_content.include?('--')).to be_truthy
      expect(delivered_mail.to).to eql([@probe.report_recipients])
    end
  end

  describe '#ad_user_sync_status' do
    it 'should trigger mail for AD user sync status' do
      user = add_new_user(@account)
      args = { account: @account, user: user, probe: @probe, status: {} }
      Cmdb::ProbeMailer.ad_user_sync_status(args).deliver_custom
      delivered_mail = @mock_smtp.delivered_mails.first
      expect(delivered_mail.to).to eql([user.email])
      expect(delivered_mail.subject).to eql('Active Directory users import status Notification')
      mail_content = delivered_mail.body.to_json
      expect(mail_content.include?(@probe&.host_name)).to be_truthy
    end
  end

  describe '#inactive_report' do
    before do
      @probe.update(status: Itil::Probe::STATUS[:inactive])
    end

    it 'should trigger mail for inactive report' do
      args = {
        account: @account,
        probe: @probe,
        inactive_days: 4
      }
      Cmdb::ProbeMailer.inactive_report(args).deliver_custom
      delivered_mail = @mock_smtp.delivered_mails.first
      expect(delivered_mail.to).to eql([@probe.report_recipients])
    end

    it 'should trigger mail for inactive report with probe details' do
      location = create_location
      @probe.update({ location_id: location.id, ad_user_field_mapping_id: @account.ad_user_field_mappings.first&.id, managed_by: @account.users.first&.id })
      args = { account: @account, probe: @probe }
      Cmdb::ProbeMailer.inactive_report(args).deliver_custom
      delivered_mail = @mock_smtp.delivered_mails.first
      mail_content = delivered_mail.body.to_json
      expect(mail_content.include?(@probe.location&.name)).to be_truthy
      expect(delivered_mail.to).to eql([@probe.report_recipients])
      location.destroy
    end

    it 'should replace empty values with -- in probe details' do
      args = { account: @account, probe: @probe }
      Cmdb::ProbeMailer.inactive_report(args).deliver_custom
      delivered_mail = @mock_smtp.delivered_mails.first
      mail_content = delivered_mail.body.to_json
      expect(mail_content.include?('--')).to be_truthy
      expect(delivered_mail.to).to eql([@probe.report_recipients])
    end
  end

  describe '#sccm_error_report' do
    it 'should trigger mail for sccm configuration error report' do
      args = {
        account: @account,
        probe: @probe,
        error_type: 'configuration',
        errors: [{ table: 'VQ_COMPUTER_SYSTEMS', message: 'no attribute named `bios_uuid`'}, { table: 'VQ_COMPUTER_SYSTEMS', message: 'no attribute named `mac_address`' }]
      }
      Cmdb::ProbeMailer.sccm_error_report(args).deliver_custom
      delivered_mail = @mock_smtp.delivered_mails.first
      mail_content = delivered_mail.body.to_json
      expect(mail_content.include?(args[:errors].first[:message])).to be_truthy
      expect(delivered_mail.to).to eql([@probe.report_recipients])
    end

    it 'should trigger mail for authentication error with probe details' do
      location = create_location
      @probe.update({ location_id: location.id, managed_by: @account.users.first&.id })
      args = { account: @account, probe: @probe, error_type: 'authentication' }
      Cmdb::ProbeMailer.sccm_error_report(args).deliver_custom
      delivered_mail = @mock_smtp.delivered_mails.first
      mail_content = delivered_mail.body.to_json
      expect(mail_content.include?(@probe.location&.name)).to be_truthy
      expect(mail_content.include?('Failed to initiate SCCM probe scan due to invalid credentials')).to be_truthy
      expect(delivered_mail.to).to eql([@probe.report_recipients])
      location.destroy
    end

    it 'should trigger mail for configuration structure error' do
      args = { account: @account, probe: @probe, error_type: 'json_structure' }
      Cmdb::ProbeMailer.sccm_error_report(args).deliver_custom
      delivered_mail = @mock_smtp.delivered_mails.first
      mail_content = delivered_mail.body.to_json
      expect(mail_content.include?('Failed to initiate probe scan due to invalid json configured in SCCMTablesMapper.json')).to be_truthy
      expect(delivered_mail.to).to eql([@probe.report_recipients])
    end

    it 'should trigger mail for unknown error' do
      args = { account: @account, probe: @probe, error_type: 'unknown' }
      Cmdb::ProbeMailer.sccm_error_report(args).deliver_custom
      delivered_mail = @mock_smtp.delivered_mails.first
      mail_content = delivered_mail.body.to_json
      expect(mail_content.include?('Failed to initiate SCCM probe scan due to Configuration errors')).to be_truthy
      expect(delivered_mail.to).to eql([@probe.report_recipients])
    end
  end
end
