# frozen_string_literal: true
require_relative '../../spec_helper'

describe Itil::ProbesController do
  include Cmdb::DiscoveryHelper

  let(:probe) { get_probe(true) }
  setup :activate_authlogic

  describe '#log_crash' do
    before do
      @account.reload
      request.headers['AccessKey'] = get_probe.jwt_access_key
    end

    it 'should log the probe crash report with the given Exception' do
      post :log_crash, params: { Exception: 'Something went wrong!' }
      expect(response).to be_successful
      trend = Itil::ProbeDataTrend.find_by(probe_id: probe.id)
      expect(trend.crash_count).to be_eql(1)
      expect(trend.crash_error).to be_eql('Something went wrong!')
      JSON.parse(response.body)['success'].should be_eql true
    end

    it 'should log the probe crash report even if No Exception msg given' do
      post :log_crash
      expect(response).to be_successful
      trend = Itil::ProbeDataTrend.find_by(probe_id: probe.id)
      expect(trend.version).to be_eql(probe.version)
      JSON.parse(response.body)['success'].should be_eql true
    end

    it 'should set probe status as crashed' do
      get_probe.update(status: Itil::Probe::STATUS[:active]) if get_probe.status == Itil::Probe::STATUS[:crashed]
      post :log_crash, params: { Exception: 'Something went wrong!' }
      expect(response).to be_successful
      expect(get_probe.status).to be_eql(Itil::Probe::STATUS[:crashed])
    end

    context '#CrashReport' do
      before do
        @reports_user = add_new_user(@account)
        @crash_params = { 'Exception' => 'message = System.Data.SQLite.SQLiteException (0x800007AF): database is locked', 'ComputerName' => Faker::Name.name, 'OSName' => 'Microsoft Windows 10 Enterprise', 'OSLanguage' => 'English (United States)', 'Processor' => 'Intel(R) Core(TM) i7-6820HQ CPU @ 2.70GHz', 'RAMMemory' => '8589934592', 'SystemType' => '64-bit', 'SerialNumber' => 'SERI#{rand(1..100)}AL', 'probe' => {} }
        @realtime_low_queue_size = Sidekiq::Queues.jobs_by_queue['realtime_low'].count
      end

      after do
        @reports_user.destroy
      end

      it 'should enqueue the crash report worker' do
        config = probe.reports_configuration || {}
        config[:send_error_report] = { is_enabled: true }
        config[:reports_user_ids] = [@reports_user.id]
        probe.update({ reports_configuration: config })
        post :log_crash, params: @crash_params
        expect(response).to be_successful
        expect(Sidekiq::Queues.jobs_by_queue['realtime_low'].count).to eql(@realtime_low_queue_size + 1)
      end

      it 'should not enqueue crash report worker if the reports config is not enabled' do
        post :log_crash, params: @crash_params
        expect(response).to be_successful
        expect(Sidekiq::Queues.jobs_by_queue['realtime_low'].count).to be_eql @realtime_low_queue_size
      end

      it 'should not enqueue crash report worker if the crash report config is not enabled do' do
        config = probe.reports_configuration || {}
        config[:reports_user_ids] = [@reports_user.id]
        config[:send_error_report] = { is_enabled: false }
        probe.update(reports_configuration: config)
        post :log_crash, params: @crash_params
        expect(response).to be_successful
        expect(Sidekiq::Queues.jobs_by_queue['realtime_low'].count).to be_eql @realtime_low_queue_size
      end
    end
  end

  describe '#log_health_report' do
    before do
      @account.reload
      @health_report = {
        npcap: true,
        npcap_version: '0.996',
        vcpp: true,
        vcpp_version: '12.0.21005.1',
        no_of_ip_profiles: 5,
        no_of_users: 1000,
        no_of_devices: 5000,
        no_of_domains: 3,
        ip_profile_stats: {
          nmap: {
            avg_scan_time: '120',
            avg_devices_discovered: 3000,
            avg_devices_failed: 2000,
          },
          native: {
            avg_scan_time: '180',
            avg_devices_discovered: 3000,
            avg_devices_failed: 2000,
          },
        },
        domain_stats: {
          users: {
            avg_scan_time: '120',
            avg_users_discovered: 3000,
            avg_users_failed: 2000,
          },
          devices: {
            avg_scan_time: '180',
            avg_devices_discovered: 3000,
            avg_devices_failed: 2000,
          },
        },
        sccm: false,
        auto_upgrade_disabled: true,
      }
    end

    it 'should log the health report of the probe' do
      request.headers['AccessKey'] = get_probe.jwt_access_key
      post :log_health_report, params: { report: @health_report }
      expect(response).to be_successful
      JSON.parse(response.body)['success'].should be_eql true
    end

    it 'should not update  auto upgrade value when there is no change  of the Probe' do
      @health_report[:auto_upgrade_disabled] = true
      get_probe.is_auto_upgrade_disabled = true
      get_probe.save
      request.headers['AccessKey'] = get_probe.jwt_access_key
      post :log_health_report, params: { report: @health_report }
      expect(response).to be_successful
      expect(get_probe.is_auto_upgrade_disabled).to be_truthy
    end

    it 'should update the auto upgrade value based on the auto_upgrade_disabled from the report ' do
      @health_report[:auto_upgrade_disabled] = false
      get_probe.is_auto_upgrade_disabled = true
      get_probe.save
      request.headers['AccessKey'] = get_probe.jwt_access_key
      post :log_health_report, params: { report: @health_report }
      expect(response).to be_successful
      expect(get_probe.is_auto_upgrade_disabled).to be_falsey
    end
  end

  describe '#sccm_error_report' do
    before do
      @reports_user = add_new_user(@account)
      @sccm_probe = get_probe(true)
      @sccm_errors = { errors: [{ errorCode: 0, table: 'VQ_COMPUTER_SYSTEMS', errorMessage: 'no attribute named `bios_uuid`' },
                                { errorCode: 0, table: 'VQ_COMPUTER_SYSTEMS', errorMessage: 'no attribute named `mac_address`' }] }
      request.headers['AccessKey'] = @sccm_probe.jwt_access_key
      @realtime_low_queue_size = Sidekiq::Queues.jobs_by_queue['realtime_low'].count
    end

    after do
      @sccm_probe.destroy
      @reports_user.destroy
    end

    it 'should set the probe status to config error' do
      post :sccm_error_report, params: @sccm_errors
      expect(response).to be_successful
      expect(@sccm_probe.reload.status).to be_eql(Itil::Probe::STATUS[:config_error])
    end

    it 'should enqueue the sccm error worker' do
      config = HashWithIndifferentAccess.new()
      config[:send_error_report] = { is_enabled: true }
      config[:reports_user_ids] = [@reports_user.id]
      @sccm_probe.update({ reports_configuration: config })
      post :sccm_error_report, params: @sccm_errors
      expect(response).to be_successful
      expect(Sidekiq::Queues.jobs_by_queue['realtime_low'].count).to be_eql @realtime_low_queue_size + 1
    end

    it 'should not enqueue sccm report worker if the reports config is not enabled' do
      post :sccm_error_report, params: @sccm_errors
      expect(response).to be_successful
      expect(Sidekiq::Queues.jobs_by_queue['realtime_low'].count).to be_eql @realtime_low_queue_size
    end

    it 'should not enqueue sccm error report worker if the error report config is not enabled do' do
      config = HashWithIndifferentAccess.new()
      config[:reports_user_ids] = [@reports_user.id]
      config[:send_error_report] = { is_enabled: false }
      @sccm_probe.update(reports_configuration: config)
      post :sccm_error_report, params: @sccm_errors
      expect(response).to be_successful
      expect(Sidekiq::Queues.jobs_by_queue['realtime_low'].count).to be_eql @realtime_low_queue_size
    end
  end
end
