# frozen_string_literal: true
require 'spec_helper'

RSpec.describe WorkspaceStrategies::Helpers::Portal, type: :unit do
  include WorkspaceTestHelper

  before do
    allow(Account).to receive(:current).and_return(@account)
  end

  describe '.fetch' do
    describe 'sync_portal_to_fid' do
      it 'calls itsm_sync_portal_to_fid and returns freshid_phase3_enabled? when msp_enabled' do
        main_portal = double('Portal')
        allow(@account).to receive(:msp_enabled?).and_return(true)
        allow(@account).to receive(:multi_account_msp_enabled?).and_return(false)
        allow(@account).to receive(:freshid_phase3_enabled?).and_return(true)
        result = described_class.fetch('sync_portal_to_fid', main_portal, @account, false)
        expect(result).to be true
      end

      it 'returns true when not msp_enabled in itsm_sync_portal_to_fid' do
        main_portal = double('Portal')
        allow(@account).to receive(:msp_enabled?).and_return(false)
        allow(@account).to receive(:multi_account_msp_enabled?).and_return(false)
        result = described_class.fetch('sync_portal_to_fid', main_portal, @account, false)
        expect(result).to be true
      end
    end

    describe 'target_portal' do
      it 'calls msp_target_portal and returns schema + full_domain for main_portal' do
        portal = double('Portal', main_portal?: true, portal_url: nil)
        allow(portal).to receive(:account).and_return(double('Account', full_domain: 'example.com'))
        result = described_class.fetch('target_portal', portal, account_mode: 'msp')
        expect(result).to match(%r{^(http|https)://example\.com$})
      end
    end

    describe 'multiple_portals_flag_enabled' do
      it 'calls itsm_multiple_portals_flag_enabled when ITSM' do
        allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
        allow(Account).to receive(:current).and_return(@account)
        allow(@account).to receive(:msp_enabled?).and_return(false)
        result = described_class.fetch('multiple_portals_flag_enabled', @account)
        expect(result).to be true
      end

      it 'calls msp_multiple_portals_flag_enabled when MSP' do
        allow(@account).to receive(:mee_multiple_portals_erm?).and_return(true)
        result = described_class.fetch('multiple_portals_flag_enabled', @account, account_mode: 'msp')
        expect(result).to be true
      end
    end

    describe 'cleanup_existing_workspace_mappings' do
      it 'calls msp_cleanup_existing_workspace_mappings and invokes remove_existing_shared_settings' do
        portal = double('Portal')
        workspace_ids = [1, 2]
        allow(portal).to receive(:remove_existing_shared_settings).with(workspace_ids)
        described_class.fetch('cleanup_existing_workspace_mappings', portal, workspace_ids, [], account_mode: 'msp')
        expect(portal).to have_received(:remove_existing_shared_settings).with(workspace_ids)
      end

      it 'ITSM path returns when esm_multiple_portals_itsm? is false' do
        allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(false)
        portal = double('Portal')
        allow(SidekiqWorker).to receive(:enqueue)
        described_class.fetch('cleanup_existing_workspace_mappings', portal, [], [3], account_mode: 'itsm')
        expect(SidekiqWorker).not_to have_received(:enqueue).with(Solution::Folder::UnmapPortalWorker, anything)
      end

      it 'ITSM path returns when unmapped workspace ids are blank' do
        allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
        portal = double('Portal')
        allow(SidekiqWorker).to receive(:enqueue)
        described_class.fetch('cleanup_existing_workspace_mappings', portal, [], [], account_mode: 'itsm')
        expect(SidekiqWorker).not_to have_received(:enqueue).with(Solution::Folder::UnmapPortalWorker, anything)
      end

      it 'ITSM path expands GLOBAL unmapped set to all non-global workspace display ids minus mapped' do
        allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
        allow(@account).to receive(:workspaces_from_cache_by_display_ids).and_return({ 2 => double, 3 => double, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID => double })
        portal = double('Portal', id: 1, folder_accesses: double(where: double(destroy_all: true)))
        roots = double('RootsRelation')
        allow(roots).to receive(:where).with(workspace_id: [2, 3], portal_access_mode: :specific).and_return(double(distinct: double(ids: [])))
        allow(portal).to receive_message_chain(:solution_folders, :roots).and_return(roots)
        allow(SidekiqWorker).to receive(:enqueue)
        described_class.fetch(
          'cleanup_existing_workspace_mappings',
          portal,
          [],
          [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID],
          account_mode: 'itsm'
        )
        expect(SidekiqWorker).not_to have_received(:enqueue).with(Solution::Folder::UnmapPortalWorker, anything)
      end

      it 'ITSM path enqueues unmap worker when specific root folders match unmapped workspaces' do
        allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
        portal = double('Portal', id: 10, folder_accesses: double(where: double(destroy_all: true)))
        roots = double('RootsRelation')
        allow(roots).to receive(:where).with(workspace_id: [5], portal_access_mode: :specific).and_return(double(distinct: double(ids: [100])))
        allow(portal).to receive_message_chain(:solution_folders, :roots).and_return(roots)
        allow(SidekiqWorker).to receive(:enqueue)
        described_class.fetch('cleanup_existing_workspace_mappings', portal, [1], [5], account_mode: 'itsm')
        expect(SidekiqWorker).to have_received(:enqueue).with(Solution::Folder::UnmapPortalWorker, { folder_ids: [100] })
      end
    end

    describe 'add_default_ws_mapping' do
      it 'calls itsm_add_default_ws_mapping and adds global workspace when portal has no workspace_shared_settings' do
        portal = double('Portal')
        ws_settings = double('WorkspaceSharedSettings', any?: false)
        allow(portal).to receive(:workspace_shared_settings).and_return(ws_settings)
        allow(portal).to receive(:add_workspace).with(::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        described_class.fetch('add_default_ws_mapping', portal: portal, account_mode: 'itsm')
        expect(portal).to have_received(:add_workspace).with(::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      end

      it 'itsm_add_default_ws_mapping does not add when portal already has workspace_shared_settings' do
        portal = double('Portal')
        ws_settings = double('WorkspaceSharedSettings', any?: true)
        allow(portal).to receive(:workspace_shared_settings).and_return(ws_settings)
        allow(portal).to receive(:add_workspace)
        described_class.fetch('add_default_ws_mapping', portal: portal, account_mode: 'itsm')
        expect(portal).not_to have_received(:add_workspace)
      end
    end

    describe 'add_default_login_config' do
      it 'calls itsm_add_default_login_config and creates login_config when portal has none' do
        portal = double('Portal', id: 1, account_id: 1, account: @account)
        allow(::Portal::LoginConfig).to receive(:exists?).with(portal_id: portal.id, account_id: portal.account_id).and_return(false)
        allow(::Portal::LoginConfig).to receive(:create!).with(portal_id: portal.id, account_id: portal.account_id, login_type: ::Portal::LoginConfig::DEFAULT_LOGIN_TYPE)
        described_class.fetch('add_default_login_config', portal: portal, account_mode: 'itsm')
        expect(::Portal::LoginConfig).to have_received(:create!).with(portal_id: portal.id, account_id: portal.account_id, login_type: ::Portal::LoginConfig::DEFAULT_LOGIN_TYPE)
      end

      it 'itsm_add_default_login_config does not create when portal already has login_config' do
        portal = double('Portal', id: 1, account_id: 1)
        allow(::Portal::LoginConfig).to receive(:exists?).with(portal_id: portal.id, account_id: portal.account_id).and_return(true)
        allow(::Portal::LoginConfig).to receive(:create!)
        described_class.fetch('add_default_login_config', portal: portal, account_mode: 'itsm')
        expect(::Portal::LoginConfig).not_to have_received(:create!)
      end
    end

    describe 'portals_meta (via portals_json)' do
      it 'merges unmapped_workspaces_meta when query present in MSP portals_json' do
        scoper = double('Scoper')
        portals_list = []
        allow(described_class).to receive(:portals).with(scoper, 1, 25).and_return(portals_list)
        allow(described_class).to receive(:base_portals_meta).with(portals_list).and_return({ total: 0 })
        allow(described_class).to receive(:unmapped_workspaces_meta).with('search').and_return({ unmapped_workspaces: 5 })
        allow(PortalBlueprint).to receive(:render_as_json).and_return({ portals: [], meta: {} })
        described_class.fetch('portals_json', scoper: scoper, options: { page: 1, per_page: 25, query: 'search' }, account_mode: 'msp')
        expect(described_class).to have_received(:unmapped_workspaces_meta).with('search')
      end

      it 'uses base_portals_meta when query blank in MSP portals_json' do
        scoper = double('Scoper')
        portals_list = []
        allow(described_class).to receive(:portals).with(scoper, 1, 25).and_return(portals_list)
        allow(described_class).to receive(:base_portals_meta).with(portals_list).and_return({ total: 0 })
        allow(PortalBlueprint).to receive(:render_as_json).and_return({ portals: [], meta: { total: 0 } })
        described_class.fetch('portals_json', scoper: scoper, options: { page: 1, per_page: 25, query: nil }, account_mode: 'msp')
        expect(described_class).to have_received(:base_portals_meta).with(portals_list)
      end
    end

    describe 'itsm_request_for_change_enabled?' do
      it 'returns true when :portal key is absent (dig short-circuit)' do
        expect(described_class.send(:itsm_request_for_change_enabled?, {})).to be true
      end

      it 'returns true when mapped_workspaces is all' do
        params = { portal: { mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL } }
        expect(described_class.send(:itsm_request_for_change_enabled?, params)).to be true
      end

      it 'returns true when mapped_workspaces is not specific' do
        params = { portal: { mapped_workspaces: 'other' } }
        expect(described_class.send(:itsm_request_for_change_enabled?, params)).to be true
      end

      it 'returns true when mapped_workspaces is nil' do
        params = { portal: {} }
        expect(described_class.send(:itsm_request_for_change_enabled?, params)).to be true
      end

      it 'evaluates string-keyed params with indifferent access for specific + IT-like' do
        it_ws = instance_double(Workspace, it_like_template?: true)
        allow(@account).to receive(:workspaces_from_cache_by_display_ids).and_return({ 9 => it_ws })
        params = ActiveSupport::HashWithIndifferentAccess.new(
          'portal' => {
            'mapped_workspaces' => Portal::Constants::MAPPED_WORKSPACES_SPECIFIC,
            'workspace_display_ids' => [9]
          }
        )
        expect(described_class.send(:itsm_request_for_change_enabled?, params)).to be true
      end

      it 'returns false when specific and no workspace is IT-like' do
        biz = instance_double(Workspace, it_like_template?: false)
        allow(@account).to receive(:workspaces_from_cache_by_display_ids).and_return({ 3 => biz })
        params = {
          portal: {
            mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_SPECIFIC,
            workspace_display_ids: [3]
          }
        }
        expect(described_class.send(:itsm_request_for_change_enabled?, params)).to be false
      end

      it 'returns true when specific and at least one workspace is IT-like' do
        it_ws = instance_double(Workspace, it_like_template?: true)
        biz = instance_double(Workspace, it_like_template?: false)
        allow(@account).to receive(:workspaces_from_cache_by_display_ids).and_return({ 2 => biz, 3 => it_ws })
        params = {
          portal: {
            mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_SPECIFIC,
            workspace_display_ids: [2, 3]
          }
        }
        expect(described_class.send(:itsm_request_for_change_enabled?, params)).to be true
      end

      it 'returns true when specific and any? short-circuits after cache miss then IT-like workspace' do
        it_ws = instance_double(Workspace, it_like_template?: true)
        allow(@account).to receive(:workspaces_from_cache_by_display_ids).and_return({ 7 => it_ws })
        params = {
          portal: {
            mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_SPECIFIC,
            workspace_display_ids: [99, 7]
          }
        }
        expect(described_class.send(:itsm_request_for_change_enabled?, params)).to be true
      end

      it 'returns false when specific and workspace_display_ids is empty' do
        allow(@account).to receive(:workspaces_from_cache_by_display_ids).and_return({})
        params = {
          portal: {
            mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_SPECIFIC,
            workspace_display_ids: []
          }
        }
        expect(described_class.send(:itsm_request_for_change_enabled?, params)).to be false
      end

      it 'coerces string workspace_display_ids for cache lookup' do
        it_ws = instance_double(Workspace, it_like_template?: true)
        allow(@account).to receive(:workspaces_from_cache_by_display_ids).and_return({ 8 => it_ws })
        params = {
          portal: {
            mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_SPECIFIC,
            workspace_display_ids: %w[8]
          }
        }
        expect(described_class.send(:itsm_request_for_change_enabled?, params)).to be true
      end

      it 'returns false when specific and display id is absent from workspaces_from_cache_by_display_ids' do
        allow(@account).to receive(:workspaces_from_cache_by_display_ids).and_return({})
        params = {
          portal: {
            mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_SPECIFIC,
            workspace_display_ids: [42]
          }
        }
        expect(described_class.send(:itsm_request_for_change_enabled?, params)).to be false
      end
    end

    describe 'default_portal_attributes' do
      it 'itsm_default_portal_attributes returns {} when params have portal.configs present' do
        account = double('Account', change_request_group_ids: [1])
        params = { portal: { configs: { virtual_agent: {} } } }
        result = described_class.fetch('default_portal_attributes', account, params, account_mode: 'itsm')
        expect(result).to eq({})
      end

      it 'itsm_default_portal_attributes returns merged config when params portal.configs blank' do
        account = double('Account', change_request_group_ids: [1])
        params = { portal: {} }
        allow(::Portal).to receive(:DEFAULT_ITSM_PORTAL_CONFIG_ATTRIBUTES).and_return({ configs: {} })
        result = described_class.fetch('default_portal_attributes', account, params, account_mode: 'itsm')
        expect(result).to include(:configs)
        expect(result[:configs]).to include(:request_for_change, :change_request_group_ids)
        expect(result[:configs][:request_for_change]).to be true
      end

      it 'itsm_default_portal_attributes sets request_for_change false and omits change_request_group_ids when specific and no IT-like workspace' do
        account = double('Account', change_request_group_ids: [9])
        biz = instance_double(Workspace, it_like_template?: false)
        allow(@account).to receive(:workspaces_from_cache_by_display_ids).and_return({ 5 => biz })
        allow(::Portal).to receive(:DEFAULT_ITSM_PORTAL_CONFIG_ATTRIBUTES).and_return({ configs: {} })
        params = {
          portal: {
            mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_SPECIFIC,
            workspace_display_ids: [5]
          }
        }
        result = described_class.fetch('default_portal_attributes', account, params, account_mode: 'itsm')
        expect(result[:configs][:request_for_change]).to be false
        expect(result[:configs]).not_to have_key(:change_request_group_ids)
      end

      it 'itsm_default_portal_attributes merges change_request_group_ids when specific and an IT-like workspace is mapped' do
        account = double('Account', change_request_group_ids: [11, 12])
        it_ws = instance_double(Workspace, it_like_template?: true)
        allow(@account).to receive(:workspaces_from_cache_by_display_ids).and_return({ 4 => it_ws })
        allow(::Portal).to receive(:DEFAULT_ITSM_PORTAL_CONFIG_ATTRIBUTES).and_return({ configs: {} })
        params = {
          portal: {
            mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_SPECIFIC,
            workspace_display_ids: [4]
          }
        }
        result = described_class.fetch('default_portal_attributes', account, params, account_mode: 'itsm')
        expect(result[:configs][:request_for_change]).to be true
        expect(result[:configs][:change_request_group_ids]).to eq([11, 12])
      end

      it 'itsm_default_portal_attributes merges change_request_group_ids when mapped_workspaces is all' do
        account = double('Account', change_request_group_ids: [7])
        allow(::Portal).to receive(:DEFAULT_ITSM_PORTAL_CONFIG_ATTRIBUTES).and_return({ configs: {} })
        params = { portal: { mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL } }
        result = described_class.fetch('default_portal_attributes', account, params, account_mode: 'itsm')
        expect(result[:configs][:request_for_change]).to be true
        expect(result[:configs][:change_request_group_ids]).to eq([7])
      end

      it 'msp_default_portal_attributes returns Portal::DEFAULT_ATTRIBUTES' , account_mode: :msp do
        account = double('Account')
        params = {}
        default_attrs = { name: nil, portal_url: nil }
        stub_const('Portal::DEFAULT_ATTRIBUTES', default_attrs)
        result = described_class.fetch('default_portal_attributes', account, params, account_mode: 'msp')
        expect(result).to eq(default_attrs)
      end
    end

    describe 'portal_choices' do
      it 'msp_portal_choices returns all account portals id => name' do
        portals_relation = double('PortalsRelation')
        allow(@account).to receive(:portals).and_return(portals_relation)
        allow(portals_relation).to receive(:pluck).with(:id, :name).and_return([[1, 'Main'], [2, 'Secondary']])
        result = described_class.fetch('portal_choices', account_mode: 'msp')
        expect(result).to eq('1' => 'Main', '2' => 'Secondary')
      end

      it 'itsm_portal_choices returns all portals when not esm multi-portal or global workspace' do
        portals_relation = double('PortalsRelation')
        allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(false)
        allow(@account).to receive(:portals).and_return(portals_relation)
        allow(portals_relation).to receive(:pluck).with(:id, :name).and_return([[1, 'Main']])
        allow(Workspace).to receive(:current).and_return(double('Workspace', global_workspace?: false))
        result = described_class.fetch('portal_choices', account_mode: 'itsm')
        expect(result).to eq('1' => 'Main')
      end

      it 'itsm_portal_choices scopes portals when esm multi-portal and non-global workspace' do
        portals_relation = double('PortalsRelation')
        scoped_relation = double('ScopedPortalsRelation')
        allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
        allow(@account).to receive(:portals).and_return(portals_relation)
        allow(portals_relation).to receive(:where).with(id: [1, 2]).and_return(scoped_relation)
        allow(scoped_relation).to receive(:pluck).with(:id, :name).and_return([[1, 'Mapped']])
        allow(Workspace).to receive(:current).and_return(
          double('Workspace', global_workspace?: false, portal_ids_with_global_mapping: [1, 2])
        )
        result = described_class.fetch('portal_choices', account_mode: 'itsm')
        expect(result).to eq('1' => 'Mapped')
      end

      it 'itsm_portal_choices returns all portals in global workspace even when esm multi-portal' do
        portals_relation = double('PortalsRelation')
        allow(@account).to receive(:esm_multiple_portals_itsm?).and_return(true)
        allow(@account).to receive(:portals).and_return(portals_relation)
        allow(portals_relation).to receive(:pluck).with(:id, :name).and_return([[1, 'Main'], [2, 'Other']])
        allow(Workspace).to receive(:current).and_return(double('Workspace', global_workspace?: true))
        result = described_class.fetch('portal_choices', account_mode: 'itsm')
        expect(result).to eq('1' => 'Main', '2' => 'Other')
      end
    end

    describe 'add_user_mapping_type' do
      it 'itsm_add_user_mapping_type sets user_portal_mapping_type when login_config present' do
        body = {}
        login_config = double('LoginConfig', login_type: :some_type)
        stub_const('::Portal::LoginConfig::FRESHID_TYPE_MAP', { some_type: 'freshid_type' }.with_indifferent_access)
        described_class.send(:itsm_add_user_mapping_type, body, login_config)
        expect(body['user_portal_mapping_type']).to eq('freshid_type')
      end

      it 'itsm_add_user_mapping_type leaves body unchanged when login_config nil' do
        body = { other: 1 }
        described_class.send(:itsm_add_user_mapping_type, body, nil)
        expect(body).to eq({ other: 1 })
      end
    end

    describe 'url (itsm_url)' do
      it 'returns the provided portal full_url when present' do
        portal = double('Portal', full_url: 'portal-1-full-url')
        result = described_class.fetch('url', portal, account_mode: 'itsm')
        expect(result).to eq('portal-1-full-url')
      end

      it 'falls back to itsm_default_portal full_url when portal is nil' do
        default_portal = double('Portal', full_url: 'main-portal-full-url')
        allow(::Portal).to receive(:current).and_return(default_portal)
        result = described_class.fetch('url', nil, account_mode: 'itsm')
        expect(result).to eq('main-portal-full-url')
      end
    end
  end
end
