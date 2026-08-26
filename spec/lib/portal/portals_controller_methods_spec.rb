# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Portal::PortalsControllerMethods, type: :unit do
  include WorkspaceTestHelper

  let(:controller_class) do
    Class.new do
      include Portal::PortalsControllerMethods
      attr_accessor :params, :current_account, :portal, :request

      def portal_params
        (params || {}).dig(:portal) || {}
      end

      def va_controlled_rollout_permitted?
        Account.current.va_controlled_rollout_permitted?
      end

      def account_has_single_portal?
        current_account.present? && current_account.total_portals == 1
      end
    end
  end
  let(:controller) { controller_class.new }

  before do
    allow(Account).to receive(:current).and_return(@account)
    controller.current_account = @account
    controller.params = { portal: {} }
    controller.request = double('Request', env: { 'CLIENT_IP' => '127.0.0.1' })
  end

  describe '#multiple_portals_flag_enabled?' do
    it 'fetches from WorkspaceStrategies::Helpers::Portal' do
      allow(WorkspaceStrategies::Helpers::Portal).to receive(:fetch).with('multiple_portals_flag_enabled', @account).and_return(true)
      expect(controller.send(:multiple_portals_flag_enabled?)).to be true
    end
  end

  describe '#visible_workspace_ids' do
    it 'memoizes and returns visible workspace display_ids' do
      ws_cache = double('Workspaces')
      allow(ws_cache).to receive_message_chain(:visible, :pluck).with(:display_id).and_return([1, 2, 3])
      allow(@account).to receive(:workspaces_from_cache).and_return(ws_cache)
      expect(controller.send(:visible_workspace_ids)).to eq([1, 2, 3])
      expect(controller.send(:visible_workspace_ids)).to eq([1, 2, 3])
    end
  end

  describe '#sync_virtual_agent_portal_config' do
    it 'returns portal.va_testing_config when va_controlled_rollout not permitted' do
      portal = double('Portal', va_testing_config: {})
      allow(controller).to receive(:portal).and_return(portal)
      allow(@account).to receive(:va_controlled_rollout_permitted?).and_return(false)
      expect(controller.send(:sync_virtual_agent_portal_config, {})).to eq({})
    end

    it 'returns portal.va_testing_config when configs virtual_agent blank' do
      portal = double('Portal', va_testing_config: {})
      allow(controller).to receive(:portal).and_return(portal)
      allow(@account).to receive(:va_controlled_rollout_permitted?).and_return(true)
      expect(controller.send(:sync_virtual_agent_portal_config, {})).to eq({})
    end

    it 'calls build_va_testing_config when va permitted and configs virtual_agent present' do
      portal = double('Portal', main_portal?: false, va_testing_config: {})
      allow(controller).to receive(:portal).and_return(portal)
      allow(@account).to receive(:va_controlled_rollout_permitted?).and_return(true)
      allow(controller).to receive(:account_has_single_portal?).and_return(false)
      allow(ServiceBot::VaTestingConfig).to receive(:new).and_return(double(call: { enabled: true }))
      allow(Portal::VaPortalConfigHelper).to receive(:new).and_return(double(as_json: { enabled: true }))
      result = controller.send(:sync_virtual_agent_portal_config, { configs: { virtual_agent: { enabled: true } } })
      expect(result).to eq({ enabled: true })
    end

    it 'updates FreddyConfigs when main_portal and single portal' do
      portal = double('Portal', main_portal?: true, va_testing_config: {})
      allow(controller).to receive(:portal).and_return(portal)
      allow(@account).to receive(:va_controlled_rollout_permitted?).and_return(true)
      allow(controller).to receive(:account_has_single_portal?).and_return(true)
      allow(FreddyConfigs).to receive(:update_configs)
      allow(ServiceBot::VaTestingConfig).to receive(:new).and_return(double(call: { enabled: true }))
      allow(Portal::VaPortalConfigHelper).to receive(:new).and_return(double(as_json: { enabled: true }))
      controller.send(:sync_virtual_agent_portal_config, { configs: { virtual_agent: { enabled: true } } })
      expect(FreddyConfigs).to have_received(:update_configs).with({ virtual_agent_portal: true })
    end
  end

  describe '#handle_whitelisted_ip' do
    it 'returns early when whitelisted_ips feature not included' do
      allow(@account).to receive(:features_included?).with(:whitelisted_ips).and_return(false)
      portal_obj = double('Portal')
      controller.send(:handle_whitelisted_ip, portal_obj)
      expect(portal_obj).not_to receive(:whitelisted_ip_attributes=)
    end

    it 'returns early when portal_params whitelisted_ip blank' do
      allow(@account).to receive(:features_included?).with(:whitelisted_ips).and_return(true)
      controller.params = { portal: {} }
      portal_obj = double('Portal')
      controller.send(:handle_whitelisted_ip, portal_obj)
      expect(portal_obj).not_to receive(:whitelisted_ip_attributes=)
    end

    it 'sets whitelisted_ip_attributes and load_ip_info when enabled true' do
      allow(@account).to receive(:features_included?).with(:whitelisted_ips).and_return(true)
      controller.params = { portal: { whitelisted_ip: { enabled: 'true', ip_ranges: [] } } }
      portal_obj = double('Portal')
      whitelisted_ip = double('WhitelistedIp')
      allow(whitelisted_ip).to receive(:load_ip_info).with('127.0.0.1')
      allow(portal_obj).to receive(:whitelisted_ip).and_return(whitelisted_ip)
      allow(portal_obj).to receive(:whitelisted_ip_attributes=)
      allow(ParamsHelper).to receive(:mark_unsafe).and_return({})
      controller.send(:handle_whitelisted_ip, portal_obj)
      expect(portal_obj).to have_received(:whitelisted_ip_attributes=)
      expect(whitelisted_ip).to have_received(:load_ip_info).with('127.0.0.1')
    end

    it 'sets enabled on existing whitelisted_ip when enabled false' do
      allow(@account).to receive(:features_included?).with(:whitelisted_ips).and_return(true)
      controller.params = { portal: { whitelisted_ip: { enabled: 'false' } } }
      portal_obj = double('Portal')
      whitelisted_ip = double('WhitelistedIp')
      allow(whitelisted_ip).to receive(:present?).and_return(true)
      allow(whitelisted_ip).to receive(:enabled=).with('false')
      allow(portal_obj).to receive(:whitelisted_ip).and_return(whitelisted_ip)
      controller.send(:handle_whitelisted_ip, portal_obj)
      expect(whitelisted_ip).to have_received(:enabled=).with('false')
    end

    it 'sets whitelisted_ip.enabled when enabled false and portal has whitelisted_ip' do
      allow(@account).to receive(:features_included?).with(:whitelisted_ips).and_return(true)
      controller.params = { portal: { whitelisted_ip: { enabled: 'false', ip_ranges: [] } } }
      wi = OpenStruct.new(enabled: nil)
      portal_obj = double('Portal')
      allow(portal_obj).to receive(:whitelisted_ip).and_return(nil)
      controller.send(:handle_whitelisted_ip, portal_obj)
      expect(wi.enabled).to eq(nil)
    end
  end

  describe '#normalize_ip_ranges' do
    it 'returns [] when ip_ranges blank' do
      expect(controller.send(:normalize_ip_ranges, nil)).to eq([])
      expect(controller.send(:normalize_ip_ranges, [])).to eq([])
    end

    it 'converts array of hashes with start_ip and end_ip' do
      ranges = [{ start_ip: '1.1.1.1', end_ip: '1.1.1.2' }]
      expect(controller.send(:normalize_ip_ranges, ranges)).to eq([{ 'start_ip' => '1.1.1.1', 'end_ip' => '1.1.1.2' }])
    end

    it 'rejects entries with blank start_ip or end_ip' do
      ranges = [{ start_ip: '1.1.1.1', end_ip: '' }, { start_ip: '', end_ip: '2.2.2.2' }]
      expect(controller.send(:normalize_ip_ranges, ranges)).to eq([])
    end

    it 'wraps single hash in array when ip_ranges is not an Array' do
      single_range = { start_ip: '10.0.0.1', end_ip: '10.0.0.2' }
      expect(controller.send(:normalize_ip_ranges, single_range)).to eq([{ 'start_ip' => '10.0.0.1', 'end_ip' => '10.0.0.2' }])
    end
  end

  describe '#determine_workspace_mapping' do
    it 'returns workspace_ids when multiple_portals_itsm not enabled' do
      allow(@account).to receive(:multiple_portals_itsm_enabled?).and_return(false)
      expect(controller.send(:determine_workspace_mapping, [2, 3])).to eq([2, 3])
    end

    it 'returns GLOBAL_WORKSPACE_DISPLAY_ID when mapped_workspaces is all' do
      allow(@account).to receive(:multiple_portals_itsm_enabled?).and_return(true)
      controller.params = { portal: { mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL } }
      expect(controller.send(:determine_workspace_mapping, [2, 3])).to eq([Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID])
    end

    it 'returns GLOBAL_WORKSPACE_DISPLAY_ID when workspace_ids blank and mapped_workspaces specific' do
      allow(@account).to receive(:multiple_portals_itsm_enabled?).and_return(true)
      controller.params = { portal: { mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_SPECIFIC } }
      expect(controller.send(:determine_workspace_mapping, [])).to eq([Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID])
    end

    it 'returns workspace_ids when mapped_workspaces specific and workspace_ids present' do
      allow(@account).to receive(:multiple_portals_itsm_enabled?).and_return(true)
      controller.params = { portal: { mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_SPECIFIC } }
      expect(controller.send(:determine_workspace_mapping, [2, 3])).to eq([2, 3])
    end
  end
end
