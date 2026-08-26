# frozen_string_literal: true
require 'spec_helper'
require_relative '../../../support/integration/account_mode/account_mode_department_spec_helper'
RSpec.describe AccountMode::MspToEsm, type: :service do
  include Integration::AccountMode::AccountModeDepartmentSpecHelper
  describe '#precheck' do
    let(:portals_relation) { instance_double('ActiveRecord::Relation') }
    let(:account_double) { instance_double(Account, id: 42, portals: portals_relation) }
    subject(:service) { described_class.new(account_double) }
    it 'allows the mode switch when portal count is within the ITSM hard max' do
      allow(portals_relation).to receive(:count).and_return(Workspace::MSP_TO_ITSM_PORTAL_HARD_MAX)
      expect(service.precheck).to eq(allowed: true, count: Workspace::MSP_TO_ITSM_PORTAL_HARD_MAX, max: Workspace::MSP_TO_ITSM_PORTAL_HARD_MAX)
    end
    it 'denies with allowed false and count/max when portal count exceeds the hard max' do
      allow(portals_relation).to receive(:count).and_return(Workspace::MSP_TO_ITSM_PORTAL_HARD_MAX + 1)
      expect(service.precheck).to eq(allowed: false, count: Workspace::MSP_TO_ITSM_PORTAL_HARD_MAX + 1, max: Workspace::MSP_TO_ITSM_PORTAL_HARD_MAX)
    end
  end
  describe 'private #extend_max_workspaces_limit!' do
    subject(:service) { described_class.new(account) }
    let(:account) { instance_double(Account, portals: portals_relation, account_additional_settings: aas) }
    let(:aas) { instance_double(AccountAdditionalSettings) }
    let(:portals_relation) { instance_double('ActiveRecord::Relation') }
    before { allow(account).to receive(:make_current) }
    it 'does not update settings when portal count is at or below the workspace limit' do
      allow(portals_relation).to receive(:count).and_return(Workspace::WORKSPACE_LIMIT); expect(aas).not_to receive(:update_additional_settings)
      service.send(:extend_max_workspaces_limit!)
    end
    it 'raises max workspaces when portal count is above the limit and within the hard max' do
      allow(portals_relation).to receive(:count).and_return(Workspace::WORKSPACE_LIMIT + 1)
      expect(aas).to receive(:update_additional_settings).with({ max_workspaces_limit: Workspace::MSP_TO_ITSM_EXTENDED_WORKSPACE_LIMIT })
      service.send(:extend_max_workspaces_limit!)
    end
    it 'does not update settings when portal count is above the hard max' do
      allow(portals_relation).to receive(:count).and_return(Workspace::MSP_TO_ITSM_PORTAL_HARD_MAX + 1); expect(aas).not_to receive(:update_additional_settings)
      service.send(:extend_max_workspaces_limit!)
    end
  end
  describe 'private #validation_ip_for_whitelisted_ip' do
    subject(:service) { described_class.new(instance_double(Account)) }
    it 'uses string start_ip from the first range when present' do
      src = instance_double(WhitelistedIp, ip_ranges: [{ 'start_ip' => '192.168.1.1', 'end_ip' => '192.168.1.10' }])
      expect(service.send(:validation_ip_for_whitelisted_ip, src)).to eq('192.168.1.1')
    end
    it 'falls back to default when start_ip is missing (symbol end_ip only)' do
      expect(service.send(:validation_ip_for_whitelisted_ip, instance_double(WhitelistedIp, ip_ranges: [{ end_ip: '10.0.0.2' }]))).to eq('127.0.0.1')
    end
    it 'uses dig(:start_ip) when the range uses symbol keys' do
      src = instance_double(WhitelistedIp, ip_ranges: [{ start_ip: '172.16.0.1', end_ip: '172.16.0.10' }])
      expect(service.send(:validation_ip_for_whitelisted_ip, src)).to eq('172.16.0.1')
    end
    it 'returns default when ip_ranges is empty' do
      expect(service.send(:validation_ip_for_whitelisted_ip, instance_double(WhitelistedIp, ip_ranges: []))).to eq('127.0.0.1')
    end
    it 'returns default when first range omits start_ip' do
      expect(service.send(:validation_ip_for_whitelisted_ip, instance_double(WhitelistedIp, ip_ranges: [{}]))).to eq('127.0.0.1')
    end
  end
  describe 'private #migrate_whitelisted_ip' do
    subject(:service) { described_class.new(instance_double(Account)) }
    let(:portal) { instance_double(Portal, main_portal?: false) }
    let(:wip) { instance_double(WhitelistedIp) }
    before { allow(portal).to receive(:build_whitelisted_ip).and_return(wip) }
    it 'does not call load_ip_info when source is enabled but ip_ranges is blank' do
      src = instance_double(WhitelistedIp)
      allow(src).to receive_messages(enabled?: true, enabled: true, ip_ranges: [], applies_only_to_agents: false)
      expect(wip).not_to receive(:load_ip_info); allow(wip).to receive(:save).and_return(true)
      service.send(:migrate_whitelisted_ip, portal, src)
    end
    it 'calls load_ip_info with validation IP when source is enabled and ip_ranges present' do
      src = instance_double(WhitelistedIp)
      allow(src).to receive_messages(enabled?: true, enabled: true, ip_ranges: [{ 'start_ip' => '10.0.0.2', 'end_ip' => '10.0.0.9' }], applies_only_to_agents: true)
      expect(wip).to receive(:load_ip_info).with('10.0.0.2'); allow(wip).to receive(:save).and_return(true)
      service.send(:migrate_whitelisted_ip, portal, src)
    end
  end
  describe 'private #migrate_login_config' do
    subject(:service) { described_class.new(account) }
    let(:account) { instance_double(Account) }
    let(:portal) { instance_double(Portal, department_id: 55, login_config: nil) }
    let(:new_tree) { { 'itsm' => 'stub' } }
    before { allow(service).to receive(:build_itsm_login_config).with(55).and_return(new_tree) }
    it 'creates login_config when the portal has a department but no existing row' do
      expect(portal).to receive(:create_login_config!).with(account: account, login_type: :specific, login_configs: new_tree)
      service.send(:migrate_login_config, portal)
    end
  end
  describe 'private #setup_esm_portal!' do
    subject(:service) { described_class.new(account) }
    def stub_account_portals_find_each!(account_obj, portal_dbl)
      rel = instance_double('ActiveRecord::Relation')
      allow(account_obj).to receive(:portals).and_return(rel); allow(rel).to receive(:find_each).and_yield(portal_dbl); allow(portal_dbl).to receive(:workspaces=)
    end
    def run_setup_expecting_no_migrate_whitelisted!(portal_dbl = instance_double(Portal))
      stub_account_portals_find_each!(account, portal_dbl); expect(service).not_to receive(:migrate_whitelisted_ip); allow(service).to receive(:migrate_login_config)
      service.send(:setup_esm_portal!)
    end
    let(:account) { instance_double(Account, id: 88) }
    let(:main_portal_dbl) { instance_double(Portal) }
    let(:wip_src) { instance_double(WhitelistedIp, enabled?: true) }
    before do
      allow(account).to receive(:make_current); allow(account).to receive(:main_portal_from_cache).and_return(main_portal_dbl); allow(main_portal_dbl).to receive(:whitelisted_ip).and_return(wip_src)
    end
    it 'reads main_portal_from_cache.whitelisted_ip and passes it to migrate_whitelisted_ip when enabled' do
      portal = instance_double(Portal)
      stub_account_portals_find_each!(account, portal)
      expect(account).to receive(:main_portal_from_cache).at_least(:once).and_return(main_portal_dbl); expect(main_portal_dbl).to receive(:whitelisted_ip).at_least(:once).and_return(wip_src)
      expect(service).to receive(:migrate_whitelisted_ip).with(portal, wip_src); allow(service).to receive(:migrate_login_config)
      service.send(:setup_esm_portal!)
    end
    it 'does not call migrate_whitelisted_ip when main whitelisted_ip is nil' do
      allow(main_portal_dbl).to receive(:whitelisted_ip).and_return(nil)
      run_setup_expecting_no_migrate_whitelisted!
    end
    it 'does not call migrate_whitelisted_ip when main whitelisted_ip is disabled' do
      allow(main_portal_dbl).to receive(:whitelisted_ip).and_return(instance_double(WhitelistedIp, enabled?: false))
      run_setup_expecting_no_migrate_whitelisted!
    end
    it 'does not call migrate_whitelisted_ip when main_portal_from_cache is nil' do
      allow(account).to receive(:main_portal_from_cache).and_return(nil)
      run_setup_expecting_no_migrate_whitelisted!
    end
  end
  describe '#call' do
    subject(:service) { described_class.new(@account) }
    before do
      @account.make_current; @agent.make_current
      @account.features.multiple_portals_itsm.create unless @account.features_included?(:multiple_portals_itsm)
      @account.features.msp_plugin.destroy if @account.features_included?(:msp_plugin)
      @account.enable_esm_multiple_portals_itsm!; @account.clear_account_features_cache; @account.clear_account_additional_settings_from_cache
      allow(SidekiqWorker).to receive_messages(enqueue: nil, enqueue_in: nil)
      allow_any_instance_of(WhitelistedIp).to receive_messages(create_notification_to_admins: nil, update_notification_to_admins: nil)
    end
    after { User.reset_current_user }
    let(:main_portal) { @account.main_portal_from_cache }
    let!(:dept) { build_itil_department_for_account_mode_spec!('msp-esm') }
    let!(:secondary_portal) { @account.portals.create!(name: "MspToEsm #{SecureRandom.hex(4)}", portal_url: "msp-esm-#{SecureRandom.hex(6)}.example.com", main_portal: false, department_id: dept.id, language: main_portal.language, account_id: @account.id) }
    it 'enqueues CategoryFolderPortalVisibilityWorker for the account' do
      service.call
      expect(SidekiqWorker).to have_received(:enqueue).with(CategoryFolderPortalVisibilityWorker, { account_id: @account.id })
    end
    it 'assigns the global workspace to every portal' do
      service.call
      expect(@account.workspaces.where(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).pluck(:display_id)).to include(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      [@account.portals.find(main_portal.id), secondary_portal.reload].each { |p| expect(p.workspaces.pluck(:display_id)).to include(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
    end
    it 'updates login_config to ITSM-specific shape when portal has a department' do
      expect(secondary_portal.login_config).to be_present
      service.call
      lc = secondary_portal.reload.login_config
      expect(lc).to be_present; expect(lc.login_type).to eq('specific')
      expect(service.send(:get_department_from_login_configs, lc.login_configs)).to eq(dept.id); expect(service.send(:valid_itsm_portal_login_config?, lc)).to be true
    end
    it 'copies enabled main-portal whitelisted IPs to secondary portals' do
      main = main_portal
      ranges = [{ 'start_ip' => '10.0.0.1', 'end_ip' => '10.0.0.5' }]
      main_wip = main.whitelisted_ip || WhitelistedIp.new(account_id: @account.id, portal_id: main.id, applies_only_to_agents: true)
      main_wip.assign_attributes(enabled: true, ip_ranges: ranges); main_wip.load_ip_info('10.0.0.1'); main_wip.save!
      @account.remove_instance_variable(:@main_portal_cache) if @account.instance_variable_defined?(:@main_portal_cache); MemcacheKeys.delete_from_cache(MemcacheKeys.key(:account_main_portal, @account.id))
      expect(secondary_portal.whitelisted_ip).to be_blank
      service.call
      copy = secondary_portal.reload.whitelisted_ip
      expect(copy).to be_present; expect(copy).to have_attributes(enabled: true, ip_ranges: main_wip.ip_ranges, applies_only_to_agents: true)
    end
  end
  describe '#call when multiple_portals_feature_enabled? is false' do
    subject(:service) { described_class.new(account) }
    let(:account) { instance_double(Account) }
    it 'returns after make_current without enqueuing the visibility worker' do
      expect(account).to receive(:make_current); allow(account).to receive(:multiple_portals_feature_enabled?).and_return(false); expect(SidekiqWorker).not_to receive(:enqueue)
      service.call
    end
  end
end
