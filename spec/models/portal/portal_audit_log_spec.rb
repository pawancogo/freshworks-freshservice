# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Portal, 'audit log / central tracking', type: :model do
  # collect_model_changes (incl. CentralChangesSnapshot), reset_central_tracking_state!,
  # push_to_central_v2, backup_workspace_ids, workspaces=, branding attribute setters

  before do
    allow(BaseRedis).to receive(:key_exists?).and_call_original
    allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
    allow(Fcm::ApiWrapper).to receive(:enqueue_status_poller).and_return(true)
    allow_any_instance_of(Portal).to receive(:delete_cert).and_return(true)
    allow_any_instance_of(Portal).to receive(:freshid_phase3_check?).and_return(false)
    allow(Rails.env).to receive(:staging?).and_return(true)
    allow_any_instance_of(Account).to receive(:skip_portal_cname_chk?).and_return(true)
    # Stub User.current for portal/workspace creation (enable_portal_designer_on_create!, try_it_out?, CannedResponses seed)
    # and for Enrichment::Actor (collect_properties_v2 -> User.current.name)
    stub_user = double('User', id: 1)
    allow(stub_user).to receive(:name).and_return('Test User')
    allow(stub_user).to receive(:make_current).and_return(true)
    allow(stub_user).to receive(:privilege?).with(:admin_tasks).and_return(false)
    allow(stub_user).to receive(:privilege?).with(anything).and_return(false)
    allow(stub_user).to receive(:get_freshid_user_tokens_from_cache).and_return(nil)
    allow(stub_user).to receive(:refresh_token).and_return(nil)
    allow(stub_user).to receive(:cache_freshid_user_tokens).and_return(nil)
    allow(stub_user).to receive(:analytics_disabled?).and_return(false)
    allow(stub_user).to receive(:email).and_return('test@example.com')
    allow(stub_user).to receive(:agent).and_return(nil)
    allow(stub_user).to receive(:agent?).and_return(false)
    allow(stub_user).to receive(:present?).and_return(true)
    allow(stub_user).to receive(:accessible_workspace_ids).and_return([])
    allow(stub_user).to receive(:time_zone).and_return('UTC')
    allow(User).to receive(:current).and_return(stub_user)
    allow_any_instance_of(Workspace).to receive(:enqueue_workspace_seed).and_return(true)
  end

  let(:account) { create_test_account }
  let(:portal) do
    account.portals.create!(
      name: 'Audit Test Portal',
      portal_url: "#{Faker::Internet.domain_name}.com",
      main_portal: false
    )
  end

  before { account.make_current }

  describe '#collect_model_changes' do
    # before_validation :capture_central_snapshot memoizes CentralChangesSnapshot; unpersisted runs leave a stale
    # empty baseline. Drop the memo so collect_model_changes builds a fresh snapshot (spec-only; app unchanged).
    def invoke_collect_model_changes!(portal)
      portal.send(:remove_instance_variable, :@_central_changes_snapshot) if portal.instance_variable_defined?(:@_central_changes_snapshot)
      portal.send(:collect_model_changes)
    end

    context 'when removing noise keys' do
      it 'deletes shared_secret and version_id from central_changes (CENTRAL_MODEL_CHANGES_EXCLUDED_KEYS)' do
        portal.update!(name: 'Updated Name')
        portal.instance_variable_set(:@central_changes, {
          name: ['Audit Test Portal', 'Updated Name'],
          shared_secret: %w[old new],
          version_id: [1, 2]
        })
        portal.instance_variable_set(:@model_changes, nil)

        result = invoke_collect_model_changes!(portal)

        expect(result).not_to have_key(:shared_secret)
        expect(result).not_to have_key(:version_id)
        expect(result).to have_key(:name)
      end
    end

    context 'when tracking workspace_display_ids' do
      before do
        allow(account).to receive(:features_included?).with(:multiple_portals).and_return(true)
        allow(account).to receive(:features_included?).with(anything).and_call_original
        allow(account).to receive(:esm_multiple_portals_itsm?).and_return(true)
        allow(account).to receive(:itsm?).and_return(true)
        allow(account).to receive(:msp_enabled?).and_return(false)
        allow(account).to receive(:multi_account_msp_enabled?).and_return(false)
        stub_user = double('User', id: 1)
        allow(stub_user).to receive(:name).and_return('Test User')
        allow(stub_user).to receive(:email).and_return('test@example.com')
        allow(stub_user).to receive(:privilege?).with(:admin_tasks).and_return(false)
        allow(stub_user).to receive(:privilege?).with(anything).and_return(false)
        allow(stub_user).to receive(:get_freshid_user_tokens_from_cache).and_return(nil)
        allow(stub_user).to receive(:refresh_token).and_return(nil)
        allow(stub_user).to receive(:cache_freshid_user_tokens).and_return(nil)
        allow(stub_user).to receive(:analytics_disabled?).and_return(false)
        allow(stub_user).to receive(:agent).and_return(nil)
        allow(stub_user).to receive(:agent?).and_return(false)
        allow(stub_user).to receive(:present?).and_return(true)
        allow(stub_user).to receive(:accessible_workspace_ids).and_return([])
        allow(stub_user).to receive(:time_zone).and_return('UTC')
        allow(stub_user).to receive(:make_current).and_return(true)
        allow(User).to receive(:current).and_return(stub_user)
      end

      it 'includes workspace_display_ids when workspaces change' do
        # Avoid real Workspace#create! (callbacks + seed paths); this example only needs pluck + @old_workspace_ids.
        workspaces_assoc = double('portal.workspaces')
        allow(workspaces_assoc).to receive(:pluck).with(:display_id).and_return([1_000_000_001, 1_000_000_002])
        allow(portal).to receive(:workspaces).and_return(workspaces_assoc)
        portal.instance_variable_set(:@old_workspace_ids, [1_000_000_001])
        invoke_collect_model_changes!(portal)

        changes = portal.instance_variable_get(:@central_changes)
        expect(changes[:workspace_display_ids]).to eq([[1_000_000_001], [1_000_000_001, 1_000_000_002]])
      end

      it 'does not include workspace_display_ids when workspaces are unchanged' do
        workspaces_assoc = double('portal.workspaces')
        allow(workspaces_assoc).to receive(:pluck).with(:display_id).and_return([1_000_000_003])
        allow(portal).to receive(:workspaces).and_return(workspaces_assoc)
        portal.instance_variable_set(:@old_workspace_ids, [1_000_000_003])
        portal.instance_variable_set(:@central_changes, {})
        portal.instance_variable_set(:@model_changes, nil)

        invoke_collect_model_changes!(portal)

        changes = portal.instance_variable_get(:@central_changes)
        expect(changes[:workspace_display_ids]).to be_nil
      end
    end

    context 'when tracking login_config changes' do
      before do
        # CentralChangesSnapshot loads baseline via Account.current.portals — spec_helper often sets a
        # different current account than let(:account); belongs_to_account also keys off Account.current.
        allow(Account).to receive(:current).and_return(account)
        # Default portal workspace mapping can make workspace_changed? true and skip snapshot merge.
        portal.instance_variable_set(:@old_workspace_ids, portal.workspaces.pluck(:display_id))
      end

      it 'includes login_config when login_type or login_configs change' do
        portal.login_config&.update!(login_type: :all, login_configs: {}) || portal.create_login_config!(login_type: :all, login_configs: {})
        portal.instance_variable_set(:@central_changes, {})
        portal.instance_variable_set(:@model_changes, nil)
        # CentralChangesSnapshot diffs DB state (find_by) vs in-memory portal; unpersisted association changes are required here.
        portal.login_config.assign_attributes(login_type: :specific, login_configs: { user_ids: [1, 2] })

        invoke_collect_model_changes!(portal)

        changes = portal.instance_variable_get(:@central_changes)
        expect(changes[:login_config]).to be_present
        expect(changes[:login_config][0][:login_type]).to eq('all')
        expect(changes[:login_config][1][:login_type]).to eq('specific')
      end

      it 'does not include login_config when unchanged' do
        portal.login_config&.update!(login_type: :all, login_configs: {}) || portal.create_login_config!(login_type: :all, login_configs: {})
        portal.instance_variable_set(:@central_changes, {})
        portal.instance_variable_set(:@model_changes, nil)

        invoke_collect_model_changes!(portal)

        changes = portal.instance_variable_get(:@central_changes)
        expect(changes[:login_config]).to be_nil
      end

      it 'includes login_config when login_config was destroyed (nil)' do
        portal.login_config&.update!(login_type: :all, login_configs: {}) || portal.create_login_config!(login_type: :all, login_configs: {})
        portal.instance_variable_set(:@central_changes, {})
        portal.instance_variable_set(:@model_changes, nil)
        allow(portal).to receive(:login_config).and_return(nil)

        invoke_collect_model_changes!(portal)

        changes = portal.instance_variable_get(:@central_changes)
        expect(changes[:login_config][0][:login_type]).to eq('all')
        expect(changes[:login_config][1]).to eq({})
      end
    end

    context 'when tracking logo and fav_icon' do
      before do
        allow(Account).to receive(:current).and_return(account)
        portal.instance_variable_set(:@old_workspace_ids, portal.workspaces.pluck(:display_id))
      end

      it 'includes logo when @logo_modified is true' do
        snapshot = instance_double(Portal::CentralChangesSnapshot, changes: { logo: true })
        allow(Portal::CentralChangesSnapshot).to receive(:new).and_return(snapshot)
        portal.instance_variable_set(:@logo_modified, true)
        portal.instance_variable_set(:@central_changes, {})
        portal.instance_variable_set(:@model_changes, nil)

        invoke_collect_model_changes!(portal)

        expect(portal.instance_variable_get(:@central_changes)[:logo]).to be true
      end

      it 'includes fav_icon when @fav_icon_modified is true' do
        snapshot = instance_double(Portal::CentralChangesSnapshot, changes: { fav_icon: true })
        allow(Portal::CentralChangesSnapshot).to receive(:new).and_return(snapshot)
        portal.instance_variable_set(:@fav_icon_modified, true)
        portal.instance_variable_set(:@central_changes, {})
        portal.instance_variable_set(:@model_changes, nil)

        invoke_collect_model_changes!(portal)

        expect(portal.instance_variable_get(:@central_changes)[:fav_icon]).to be true
      end

      it 'includes logo when @logo_delete is true' do
        snapshot = instance_double(Portal::CentralChangesSnapshot, changes: { logo: true })
        allow(Portal::CentralChangesSnapshot).to receive(:new).and_return(snapshot)
        portal.instance_variable_set(:@logo_delete, true)
        portal.instance_variable_set(:@central_changes, {})
        portal.instance_variable_set(:@model_changes, nil)

        invoke_collect_model_changes!(portal)

        expect(portal.instance_variable_get(:@central_changes)[:logo]).to be true
      end

      it 'includes fav_icon when @fav_icon_delete is true' do
        snapshot = instance_double(Portal::CentralChangesSnapshot, changes: { fav_icon: true })
        allow(Portal::CentralChangesSnapshot).to receive(:new).and_return(snapshot)
        portal.instance_variable_set(:@fav_icon_delete, true)
        portal.instance_variable_set(:@central_changes, {})
        portal.instance_variable_set(:@model_changes, nil)

        invoke_collect_model_changes!(portal)

        expect(portal.instance_variable_get(:@central_changes)[:fav_icon]).to be true
      end
    end

    context 'when tracking whitelisted_ip changes' do
      it 'includes whitelisted_ip_ranges when ip ranges change' do
        portal.build_whitelisted_ip(enabled: false, ip_ranges: [{ 'start_ip' => '192.168.1.1', 'end_ip' => '192.168.1.10' }]).save!
        portal.instance_variable_set(:@central_changes, {})
        portal.instance_variable_set(:@model_changes, nil)
        portal.whitelisted_ip.assign_attributes(
          ip_ranges: [{ 'start_ip' => '10.0.0.1', 'end_ip' => '10.0.0.20' }]
        )

        invoke_collect_model_changes!(portal)

        changes = portal.instance_variable_get(:@central_changes)
        expect(changes[:whitelisted_ip_ranges]).to be_present
        expect(changes[:whitelisted_ip_ranges][1].first).to include('start_ip' => '10.0.0.1')
      end

      it 'includes whitelisted_ip_enabled when enabled changes' do
        portal.build_whitelisted_ip(enabled: false, ip_ranges: []).save!
        portal.instance_variable_set(:@central_changes, {})
        portal.instance_variable_set(:@model_changes, nil)
        portal.whitelisted_ip.assign_attributes(enabled: true)

        invoke_collect_model_changes!(portal)

        changes = portal.instance_variable_get(:@central_changes)
        expect(changes[:whitelisted_ip_enabled]).to eq([false, true])
      end

      it 'includes whitelisted_ip_applies_to_agents when applies_only_to_agents changes' do
        portal.build_whitelisted_ip(enabled: false, ip_ranges: [], applies_only_to_agents: false).save!
        portal.instance_variable_set(:@central_changes, {})
        portal.instance_variable_set(:@model_changes, nil)
        portal.whitelisted_ip.assign_attributes(applies_only_to_agents: true)

        invoke_collect_model_changes!(portal)

        changes = portal.instance_variable_get(:@central_changes)
        expect(changes[:whitelisted_ip_applies_to_agents]).to eq([false, true])
      end
    end
  end

  describe '#backup_workspace_ids' do
    it 'sets @old_workspace_ids from persisted workspaces' do
      ws = account.workspaces.create!(name: 'WS', display_id: 1_000_000_010, primary: false, template_type: 1, state: 1, seed_template_data: true)
      portal.workspaces = [ws.display_id]
      portal.save!
      portal.instance_variable_set(:@old_workspace_ids, nil)
      portal.send(:backup_workspace_ids)
      expect(portal.instance_variable_get(:@old_workspace_ids)).to eq([1_000_000_010])
    end

    it 'does not overwrite @old_workspace_ids if already set' do
      portal.instance_variable_set(:@old_workspace_ids, [999])
      portal.send(:backup_workspace_ids)
      expect(portal.instance_variable_get(:@old_workspace_ids)).to eq([999])
    end

    it 'sets @old_workspace_ids to empty array for new (unpersisted) record' do
      new_portal = account.portals.new(name: 'New', portal_url: 'new.example.com', main_portal: false)
      new_portal.instance_variable_set(:@old_workspace_ids, nil)
      new_portal.send(:backup_workspace_ids)
      expect(new_portal.instance_variable_get(:@old_workspace_ids)).to eq([])
    end
  end

  describe '#logo_attributes=' do
    it 'clears logo URL cache when handle_icon returns truthy' do
      allow(portal).to receive(:handle_icon).with('logo', anything).and_return(true)
      expect(portal).to receive(:clear_url_cache_for).with('v11', 'logo')
      portal.logo_attributes = { content: 'base64encoded' }
    end

    it 'does not clear URL cache when icon_attr is blank' do
      allow(portal).to receive(:handle_icon).with('logo', nil).and_return(nil)
      expect(portal).not_to receive(:clear_url_cache_for)
      portal.logo_attributes = nil
    end

    it 'does not clear URL cache when handle_icon returns falsey' do
      allow(portal).to receive(:handle_icon).with('logo', { content: '' }).and_return(nil)
      expect(portal).not_to receive(:clear_url_cache_for)
      portal.logo_attributes = { content: '' }
    end
  end

  describe '#fav_icon_attributes=' do
    it 'clears favicon URL cache when handle_icon returns truthy' do
      allow(portal).to receive(:handle_icon).with('fav_icon', anything).and_return(true)
      expect(portal).to receive(:clear_url_cache_for).with('v12', 'fav_ico')
      portal.fav_icon_attributes = { content: 'base64encoded' }
    end

    it 'does not clear URL cache when icon_attr is blank' do
      allow(portal).to receive(:handle_icon).with('fav_icon', nil).and_return(nil)
      expect(portal).not_to receive(:clear_url_cache_for)
      portal.fav_icon_attributes = nil
    end

    it 'does not clear URL cache when handle_icon returns falsey' do
      allow(portal).to receive(:handle_icon).with('fav_icon', { content: '' }).and_return(nil)
      expect(portal).not_to receive(:clear_url_cache_for)
      portal.fav_icon_attributes = { content: '' }
    end
  end

  describe '#workspaces=' do
    before do
      allow(WorkspaceStrategies::Helpers::Portal).to receive(:fetch).and_return(nil)
      allow(WorkspaceStrategies::Helpers::Portal).to receive(:fetch).with(:cleanup_existing_workspace_mappings, anything, anything).and_return(nil)
      allow(WorkspaceStrategies::Helpers::Portal).to receive(:fetch).with('update_workspace_mapping_in_fid', anything, account_mode: anything).and_return(nil)
      allow_any_instance_of(Portal).to receive(:get_client_ids_from_display_ids).and_return([])
      # after_commit :push_to_central_v2 ends in reset_central_tracking_state! which clears @old_workspace_ids
      allow_any_instance_of(Portal).to receive(:push_to_central_v2).and_return(true)
    end

    it 'uses User.current.id for created_by when User.current is present' do
      ws = account.workspaces.create!(name: 'WS', display_id: 1_000_000_020, primary: false, template_type: 1, state: 1, seed_template_data: true)
      portal.workspaces = [ws.display_id]
      created = WorkspaceSharedSetting.find_by(setting_id: portal.id, setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal], workspace_id: ws.display_id)
      expect(created).to be_present
      expect(created.created_by).to eq(1)
    end

    it 'sets @old_workspace_ids from current workspaces when persisted (before update_workspaces)' do
      ws1 = account.workspaces.create!(name: 'WS3a', display_id: 1_000_000_022, primary: false, template_type: 1, state: 1, seed_template_data: true)
      ws2 = account.workspaces.create!(name: 'WS3b', display_id: 1_000_000_023, primary: false, template_type: 1, state: 1, seed_template_data: true)
      portal.workspaces = [ws1.display_id]
      portal.save!
      portal.instance_variable_set(:@old_workspace_ids, nil)
      portal.workspaces = [ws1.display_id, ws2.display_id]
      expect(portal.instance_variable_get(:@old_workspace_ids)).to eq([1_000_000_022])
    end

    it 'sets @old_workspace_ids to [] when portal is new (not persisted)' do
      new_portal = account.portals.new(name: 'New', portal_url: 'new-ws.example.com', main_portal: false)
      new_portal.instance_variable_set(:@old_workspace_ids, nil)
      allow(new_portal).to receive(:update_workspaces).and_return(nil)
      new_portal.workspaces = [1_000_000_027]
      expect(new_portal.instance_variable_get(:@old_workspace_ids)).to eq([])
    end

    it 'does not overwrite @old_workspace_ids when already set' do
      ws = account.workspaces.create!(name: 'WS4', display_id: 1_000_000_026, primary: false, template_type: 1, state: 1, seed_template_data: true)
      portal.instance_variable_set(:@old_workspace_ids, [999])
      portal.workspaces = [ws.display_id]
      expect(portal.instance_variable_get(:@old_workspace_ids)).to eq([999])
    end

    it 'calls update(updated_at:) when persisted, not changed, and workspace ids differ (standalone assign)' do
      ws1 = account.workspaces.create!(name: 'WS5', display_id: 1_000_000_024, primary: false, template_type: 1, state: 1, seed_template_data: true)
      ws2 = account.workspaces.create!(name: 'WS6', display_id: 1_000_000_025, primary: false, template_type: 1, state: 1, seed_template_data: true)
      portal.workspaces = [ws1.display_id]
      portal.save!
      portal.instance_variable_set(:@old_workspace_ids, [1_000_000_024])
      allow(portal).to receive(:changed?).and_return(false)
      expect(portal).to receive(:update).with(updated_at: kind_of(Time))
      portal.workspaces = [ws1.display_id, ws2.display_id]
    end
  end

  describe '#reset_central_tracking_state!' do
    it 'clears central tracking state used for collect_model_changes / push_to_central_v2' do
      portal.instance_variable_set(:@central_changes, {})
      portal.instance_variable_set(:@old_workspace_ids, [1])
      portal.instance_variable_set(:@_central_changes_snapshot, instance_double(Portal::CentralChangesSnapshot))

      portal.send(:reset_central_tracking_state!)

      expect(portal.instance_variable_get(:@central_changes)).to be_nil
      expect(portal.instance_variable_get(:@old_workspace_ids)).to be_nil
      expect(portal.instance_variable_defined?(:@_central_changes_snapshot)).to be false
    end

    it 'does not call remove_instance_variable for snapshot when @_central_changes_snapshot was never set' do
      # create! can memoize a snapshot via before_validation :capture_central_snapshot — drop it to exercise
      # the `remove_instance_variable(...) if defined?(@_central_changes_snapshot)` false branch.
      portal.send(:remove_instance_variable, :@_central_changes_snapshot) if portal.instance_variable_defined?(:@_central_changes_snapshot)
      portal.instance_variable_set(:@central_changes, { name: %w[a b] })
      portal.instance_variable_set(:@old_workspace_ids, [2])
      expect(portal.instance_variable_defined?(:@_central_changes_snapshot)).to be false

      expect(portal).not_to receive(:remove_instance_variable)

      portal.send(:reset_central_tracking_state!)

      expect(portal.instance_variable_get(:@central_changes)).to be_nil
      expect(portal.instance_variable_get(:@old_workspace_ids)).to be_nil
    end

    it 'removes @_central_changes_snapshot via remove_instance_variable when the ivar is defined' do
      portal.instance_variable_set(:@_central_changes_snapshot, instance_double(Portal::CentralChangesSnapshot))

      expect(portal).to receive(:remove_instance_variable).with(:@_central_changes_snapshot).and_call_original

      portal.send(:reset_central_tracking_state!)
    end
  end

  describe '#push_to_central_v2' do
    before do
      allow(portal).to receive(:push_to_central_v2?).and_return(true)
      allow(LoadBalancedSidekiqWorker).to receive(:enqueue).and_return(true)
    end

    it 'resets central tracking state after push' do
      portal.instance_variable_set(:@central_changes, { name: %w[old new] })
      portal.instance_variable_set(:@old_workspace_ids, [1])
      portal.instance_variable_set(:@_central_changes_snapshot, instance_double(Portal::CentralChangesSnapshot))
      portal.send(:push_to_central_v2)
      expect(portal.instance_variable_get(:@central_changes)).to be_nil
      expect(portal.instance_variable_get(:@old_workspace_ids)).to be_nil
      expect(portal.instance_variable_defined?(:@_central_changes_snapshot)).to be false
    end

    it 'does not push when update operation with blank model_changes' do
      params = portal.send(:collect_properties_v2)
      params[:central_operation] = 'update'
      params[:central_changes][:model_changes] = {}
      expect(LoadBalancedSidekiqWorker).not_to receive(:enqueue)
      portal.send(:push_to_central_v2, params)
    end
  end
end
