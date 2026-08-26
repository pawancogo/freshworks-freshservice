# frozen_string_literal: true

require 'spec_helper'

RSpec.describe AlohaPostSignupFidSyncWorker, type: :worker do
  subject(:worker) { described_class.new }

  let(:account_id) { 42 }
  let(:lock_key) { Redis::RedisKeys::ALOHA_POST_SIGNUP_FID_SYNC_LOCK % { account_id: account_id } }
  let(:organisation) { instance_double(Organisation, domain: 'org.example.com') }
  let(:account) do
    instance_double(
      Account,
      id: account_id,
      full_domain: 'acme.example.com',
      organisation: organisation,
      sync_extensions_fid: nil,
      account_additional_settings: account_additional_settings,
      main_portal: main_portal,
      main_portal_from_cache: main_portal_from_cache,
      workspaces_from_db: workspaces_from_db_relation,
      all_users: all_users_relation,
      all_agents: all_agents_relation,
      roles: roles_collection,
      users: users_relation,
      admin_email: 'admin@example.com',
      clients: clients_relation,
      esm_multiple_portals_itsm?: esm_multiple_portals_itsm,
      itsm?: itsm,
      msp?: msp,
      er_rbac_platform_integration?: er_rbac_platform_integration,
      itsm_change_risk_mgmt?: itsm_change_risk_mgmt,
      groups: account_groups
    )
  end

  let(:account_groups) { [] }

  let(:account_additional_settings) { nil }
  let(:main_portal) { nil }
  let(:main_portal_from_cache) { main_portal }
  let(:workspaces_from_db_relation) { instance_double(ActiveRecord::Relation) }
  let(:all_users_relation) { instance_double(ActiveRecord::Relation) }
  let(:all_agents_relation) { instance_double(ActiveRecord::Relation) }
  let(:roles_collection) { [] }
  let(:users_relation) { instance_double(ActiveRecord::Relation) }
  let(:clients_relation) { instance_double(ActiveRecord::Relation) }
  let(:esm_multiple_portals_itsm) { false }
  let(:itsm) { false }
  let(:msp) { false }
  let(:er_rbac_platform_integration) { false }
  let(:itsm_change_risk_mgmt) { false }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(BaseRedis).to receive(:with_lock).and_yield
    allow(Rails.logger).to receive(:tagged).and_yield
    allow(Rails.logger).to receive(:info)
    allow(Rails.logger).to receive(:error)
    allow(Freshid::V2::Models::Account).to receive(:find_by_domain).and_return(
      Struct.new(:id).new('fid-account')
    )
  end

  describe 'constants and sidekiq options' do
    it 'inherits BaseWorker and matches lock TTL, sync steps, and Sidekiq options' do
      expect(described_class.superclass).to eq(BaseWorker)
      expect(described_class::LOCK_TTL).to eq(5.minutes.to_i)
      expect(described_class::SYNC_STEPS).to eq(
        %i[
          sync_default_roles_to_fid
          sync_users
          sync_agents
          sync_workspaces_create_at_fid
          sync_extension_creates_after_aloha_signup
          sync_portal
          sync_default_admin_user_role_to_fid
          sync_groups
          sync_agents_fid_product_group
        ]
      )
      opts = described_class.get_sidekiq_options
      queue = opts['queue'] || opts[:queue]
      expect(queue.to_s).to eq('signup')
      expect(opts['retry'] || opts[:retry]).to eq(3)
    end
  end

  describe '#perform' do
    it 'runs the sync under a namespaced Redis lock with LOCK_TTL' do
      # Avoid executing real sync logic (relations are instance_doubles without find_each, etc.)
      AlohaPostSignupFidSyncWorker::SYNC_STEPS.each { |step| allow(worker).to receive(step) }
      expect(BaseRedis).to receive(:with_lock).with(lock_key, described_class::LOCK_TTL).and_yield
      worker.perform
    end

    context 'when the lock is already held' do
      before do
        allow(BaseRedis).to receive(:with_lock).and_raise(BaseRedis::LockAcquiredError)
      end

      it 'logs skip and does not raise' do
        expect { worker.perform }.not_to raise_error
        expect(Rails.logger).to have_received(:info).with(
          'skip: another Aloha post-signup FID sync job is already running for this account'
        )
      end
    end

    it 'runs each sync step in order' do
      AlohaPostSignupFidSyncWorker::SYNC_STEPS.each do |step|
        expect(worker).to receive(step).ordered
      end
      worker.perform
    end

    context 'when the first sync step raises' do
      before do
        allow(worker).to receive(:sync_default_roles_to_fid).and_raise(StandardError, 'sync failed')
        (AlohaPostSignupFidSyncWorker::SYNC_STEPS - [:sync_default_roles_to_fid]).each do |step|
          allow(worker).to receive(step)
        end
      end

      it 'logs via with_exception_logging and re-raises' do
        expect { worker.perform }.to raise_error(StandardError, 'sync failed')
        expect(Rails.logger).to have_received(:error).with(/exception in AlohaPostSignupFidSyncWorker#sync_default_roles_to_fid/)
      end
    end
  end

  describe '#run_sync_under_lock' do
    it 'runs all sync steps' do
      AlohaPostSignupFidSyncWorker::SYNC_STEPS.each do |step|
        expect(worker).to receive(step).ordered
      end
      worker.send(:run_sync_under_lock)
    end
  end

  describe '#ensure_freshid_account_exists!' do
    let(:org_domain) { 'org.example.com' }

    context 'when FreshID account is available on the first lookup' do
      before do
        allow(Freshid::V2::Models::Account).to receive(:find_by_domain).with(
          account.full_domain,
          org_domain
        ).and_return(Struct.new(:id).new('fid-account'))
      end

      it 'returns without raising' do
        expect { worker.send(:ensure_freshid_account_exists!) }.not_to raise_error
        expect(Rails.logger).to have_received(:info).with('FreshID account ready (lookup)')
      end
    end

    context 'when FreshID account is not ready yet' do
      before do
        allow(Freshid::V2::Models::Account).to receive(:find_by_domain).with(
          account.full_domain,
          org_domain
        ).and_return(nil)
      end

      it 'logs and raises StandardError so Sidekiq can retry' do
        msg = 'FreshID account not ready for acme.example.com (Sidekiq will retry)'
        expect { worker.send(:ensure_freshid_account_exists!) }.to raise_error(StandardError, msg)
        expect(Rails.logger).to have_received(:info).with(
          /FreshID account not found yet for acme\.example\.com; retry scheduled via Sidekiq/o
        )
      end
    end
  end

  describe 'sidekiq_retry_in' do
    it 'uses FID_ACCOUNT_LOOKUP_DELAY_SECONDS between retries for any exception' do
      block = described_class.sidekiq_retry_in_block
      expect(block.call(0, StandardError.new('x')))
        .to eq(described_class::FID_ACCOUNT_LOOKUP_DELAY_SECONDS)
      expect(block.call(1, ArgumentError.new('x')))
        .to eq(described_class::FID_ACCOUNT_LOOKUP_DELAY_SECONDS)
      expect(block.call(2, RuntimeError.new('x')))
        .to eq(described_class::FID_ACCOUNT_LOOKUP_DELAY_SECONDS)
    end
  end

  describe '#fid_account_lookup_success?' do
    context 'when response has a present id' do
      let(:response) { Struct.new(:id).new('fid-1') }

      it 'returns true' do
        expect(worker.send(:fid_account_lookup_success?, response)).to be(true)
      end
    end

    context 'when response has no usable id' do
      it 'returns false for a nil id' do
        response = Struct.new(:id).new(nil)
        expect(worker.send(:fid_account_lookup_success?, response)).to be(false)
      end

      it 'returns false when response is nil' do
        expect(worker.send(:fid_account_lookup_success?, nil)).to be(false)
      end
    end
  end

  describe '#with_exception_logging' do
    it 'yields without logging when the block succeeds' do
      expect { worker.send(:with_exception_logging, :ok) { :done } }.not_to raise_error
      expect(Rails.logger).not_to have_received(:error)
    end

    it 'logs the exception and re-raises' do
      err = StandardError.new('boom')
      allow(err).to receive(:backtrace).and_return(%w[line1 line2])

      expect do
        worker.send(:with_exception_logging, :failing) { raise err }
      end.to raise_error(StandardError, 'boom')

      expect(Rails.logger).to have_received(:error).with(
        /exception in AlohaPostSignupFidSyncWorker#failing: StandardError: boom\nline1\nline2/
      )
    end

    it 'omits backtrace in the log when backtrace is nil' do
      err = StandardError.new('no trace')
      allow(err).to receive(:backtrace).and_return(nil)

      expect do
        worker.send(:with_exception_logging, :no_bt) { raise err }
      end.to raise_error(StandardError, 'no trace')

      expect(Rails.logger).to have_received(:error).with(
        /exception in AlohaPostSignupFidSyncWorker#no_bt: StandardError: no trace\n\z/
      )
    end
  end

  describe '#current_account' do
    it 'delegates to Account.current' do
      expect(worker.send(:current_account)).to eq(account)
    end
  end

  describe '#sync_groups' do
    let(:group) { instance_double(Group, id: 7) }
    let(:account_groups) { [group] }
    let(:group_sync_service) { instance_double(Freshid::V2::Extensions::Group::GroupSyncService) }

    before do
      allow(Freshid::V2::Extensions::Group::GroupSyncService).to receive(:new).with(group).and_return(group_sync_service)
      allow(group_sync_service).to receive(:sync_fid_product_group)
    end

    it 'syncs each group to FreshID' do
      worker.send(:sync_groups)
      expect(group_sync_service).to have_received(:sync_fid_product_group)
    end

    context 'when groups are empty then present after reload' do
      let(:groups_relation) do
        rel = double('GroupsRelation')
        allow(rel).to receive(:empty?).and_return(true)
        allow(rel).to receive(:inspect).and_return('[]')
        allow(rel).to receive(:reload).and_return([group])
        rel
      end

      before do
        allow(account).to receive(:groups).and_return(groups_relation)
        allow(worker).to receive(:sleep)
      end

      it 'sleeps and reloads before syncing groups' do
        worker.send(:sync_groups)
        expect(worker).to have_received(:sleep).with(5)
        expect(group_sync_service).to have_received(:sync_fid_product_group)
      end
    end
  end

  describe '#sync_users' do
    let(:deleted_user) { instance_double(User, deleted?: true, is_account_admin?: false, inspect: 'u-del') }
    let(:admin_user) { instance_double(User, deleted?: false, is_account_admin?: true, inspect: 'u-adm') }
    let(:normal_user) { instance_double(User, deleted?: false, is_account_admin?: false, inspect: 'u-norm') }

    before do
      allow(all_users_relation).to receive(:find_each).and_yield(deleted_user).and_yield(admin_user).and_yield(normal_user)
      allow(admin_user).to receive(:create_freshid_v2_user)
      allow(admin_user).to receive(:save!)
      allow(normal_user).to receive(:create_freshid_v2_user)
      allow(normal_user).to receive(:save!)
    end

    context 'when the synced normal user is not an agent' do
      before do
        allow(normal_user).to receive(:agent?).and_return(false)
        allow(normal_user).to receive(:sync_extensions_fid).with(:create)
      end

      it 'creates FreshID users for non-deleted, non-admin users and syncs extensions' do
        expect(deleted_user).not_to receive(:create_freshid_v2_user)
        expect(admin_user).not_to receive(:create_freshid_v2_user)
        expect(admin_user).not_to receive(:save!)
        expect(normal_user).to receive(:create_freshid_v2_user)
        expect(normal_user).to receive(:save!)
        worker.send(:sync_users)
        expect(normal_user).to have_received(:sync_extensions_fid).with(:create)
      end

      context 'when logging after sync' do
        it 'logs after Sync user (covers post–sync_extensions_fid path)' do
          worker.send(:sync_users)
          expect(Rails.logger).to have_received(:tagged).with(/after Sync user/)
        end
      end
    end

    context 'when the synced normal user is an agent' do
      before do
        allow(normal_user).to receive(:agent?).and_return(true)
      end

      it 'does not call sync_extensions_fid because agents skip that branch' do
        expect(normal_user).not_to receive(:sync_extensions_fid)
        worker.send(:sync_users)
      end
    end
  end

  describe '#sync_agents' do
    let(:skipped_blank_user_agent) { instance_double(Agent, user: nil) }
    let(:deleted_u) { instance_double(User, deleted?: true, freshid_user_id: nil) }
    let(:skipped_deleted_agent) { instance_double(Agent, user: deleted_u) }
    let(:fid_user) { instance_double(User, deleted?: false, freshid_user_id: 'fid-existing', inspect: 'u-fid') }
    let(:skipped_fid_agent) { instance_double(Agent, user: fid_user, inspect: 'ag-skip-fid') }
    let(:sync_u) { instance_double(User, deleted?: false, freshid_user_id: nil, inspect: 'u-sync') }
    let(:sync_agent) do
      instance_double(Agent, user: sync_u, inspect: 'ag-sync', save!: true)
    end

    before do
      allow(all_agents_relation).to receive(:includes).with(:user).and_return(all_agents_relation)
      allow(all_agents_relation).to receive(:find_each)
        .and_yield(skipped_blank_user_agent)
        .and_yield(skipped_deleted_agent)
        .and_yield(skipped_fid_agent)
        .and_yield(sync_agent)
      allow(sync_agent).to receive(:sync_extensions_fid).with(:create)
    end

    it 'saves and syncs extensions only for agents whose user needs a FreshID user' do
      expect(skipped_blank_user_agent).not_to receive(:save!)
      expect(skipped_deleted_agent).not_to receive(:save!)
      expect(skipped_fid_agent).not_to receive(:save!)
      expect(sync_agent).to receive(:save!)
      worker.send(:sync_agents)
      expect(sync_agent).to have_received(:sync_extensions_fid).with(:create)
      expect(Rails.logger).to have_received(:info).with(/sync_agents start/)
      expect(Rails.logger).to have_received(:info).with(/sync_agents agent=/)
    end
  end

  describe '#sync_agents_fid_product_group' do
    let(:blank_user_agent) { instance_double(Agent, user: nil, product_group_sync_enabled?: true) }
    let(:deleted_user) { instance_double(User, deleted?: true, freshid_user_id: nil) }
    let(:deleted_user_agent) { instance_double(Agent, user: deleted_user, product_group_sync_enabled?: true) }
    let(:active_user) { instance_double(User, deleted?: false, freshid_user_id: nil) }
    let(:pg_off_agent) { instance_double(Agent, user: active_user, product_group_sync_enabled?: false) }
    let(:fid_present_user) { instance_double(User, deleted?: false, freshid_user_id: 'fid-1') }
    let(:fid_present_agent) { instance_double(Agent, user: fid_present_user, product_group_sync_enabled?: true) }
    let(:sync_agent) do
      instance_double(
        Agent,
        user: active_user,
        product_group_sync_enabled?: true,
        inspect: 'agent-sync'
      )
    end

    before do
      allow(all_agents_relation).to receive(:includes).with(:user).and_return(all_agents_relation)
      allow(all_agents_relation).to receive(:find_each).and_yield(blank_user_agent).and_yield(deleted_user_agent)
        .and_yield(pg_off_agent).and_yield(fid_present_agent).and_yield(sync_agent)
      allow(fid_present_agent).to receive(:sync_fid_product_group)
      allow(sync_agent).to receive(:sync_fid_product_group)
    end

    it 'syncs product group only when enabled and FreshID user exists' do
      worker.send(:sync_agents_fid_product_group)
      expect(fid_present_agent).to have_received(:sync_fid_product_group)
      expect(sync_agent).not_to have_received(:sync_fid_product_group)
    end

    context 'when FreshID user exists but product group sync is disabled' do
      let(:pg_disabled_user) { instance_double(User, deleted?: false, freshid_user_id: 'fid-1') }
      let(:pg_disabled_agent) do
        instance_double(Agent, user: pg_disabled_user, product_group_sync_enabled?: false, inspect: 'agent-pg-off')
      end

      before do
        allow(all_agents_relation).to receive(:find_each).and_yield(pg_disabled_agent)
      end

      it 'skips sync_fid_product_group when product_group_sync_enabled? is false' do
        expect(pg_disabled_agent).not_to receive(:sync_fid_product_group)
        worker.send(:sync_agents_fid_product_group)
      end
    end

    context 'when FreshID user exists and product group sync is enabled' do
      let(:enabled_user) { instance_double(User, deleted?: false, freshid_user_id: 'fid-1') }
      let(:enabled_agent) do
        instance_double(Agent, user: enabled_user, product_group_sync_enabled?: true, inspect: 'agent-pg-on')
      end

      before do
        allow(all_agents_relation).to receive(:find_each).and_yield(enabled_agent)
        allow(enabled_agent).to receive(:sync_fid_product_group)
      end

      it 'logs and calls sync_fid_product_group' do
        worker.send(:sync_agents_fid_product_group)
        expect(enabled_agent).to have_received(:sync_fid_product_group)
        expect(Rails.logger).to have_received(:info).with(/Product group agent=/)
      end
    end
  end

  describe '#sync_extension_creates_after_aloha_signup' do
    let(:aas) { instance_double(AccountAdditionalSettings, sync_extensions_fid: nil) }
    let(:account_additional_settings) { aas }
    let(:main_portal) { instance_double(Portal, sync_extensions_fid: nil) }

    before do
      allow(Workspace).to receive(:global_workspace).and_return(nil)
    end

    it 'syncs account, additional settings, and main portal; skips alert config when no global workspace' do
      expect(account).to receive(:sync_extensions_fid).with(:create)
      expect(aas).to receive(:sync_extensions_fid).with(:create)
      expect(main_portal).to receive(:sync_extensions_fid).with(:create)
      expect(Config).not_to receive(:find_by)

      worker.send(:sync_extension_creates_after_aloha_signup)
    end

    context 'when a global workspace exists' do
      let(:global_ws) { instance_double(Workspace, display_id: 1) }
      let(:alert_cfg) { instance_double(Config, sync_extensions_fid: nil) }

      before do
        allow(Workspace).to receive(:global_workspace).and_return(global_ws)
        allow(Config).to receive(:find_by).with(
          account_id: account_id,
          config_type: Config::TYPES[:alert_management],
          workspace_id: global_ws.display_id
        ).and_return(alert_cfg)
      end

      it 'syncs alert-management config when present' do
        expect(alert_cfg).to receive(:sync_extensions_fid).with(:create)
        worker.send(:sync_extension_creates_after_aloha_signup)
      end

      context 'when alert config is missing' do
        before do
          allow(Config).to receive(:find_by).and_return(nil)
        end

        it 'does not call sync on a nil config' do
          expect { worker.send(:sync_extension_creates_after_aloha_signup) }.not_to raise_error
        end
      end
    end
  end

  describe '#sync_workspaces_create_at_fid' do
    let(:wsu) { instance_double(WorkspaceUser, id: 303, inspect: 'wsu') }
    let(:workspace) do
      instance_double(
        Workspace,
        id: 101,
        display_id: 202,
        create_or_update_workspace_at_fid: nil,
        save!: true,
        inspect: 'ws',
        workspace_users: ws_users_relation,
        non_global_it_like_template?: false
      )
    end
    let(:ws_users_relation) { instance_double(ActiveRecord::Relation) }

    before do
      allow(workspaces_from_db_relation).to receive(:find_each).and_yield(workspace)
      allow(ws_users_relation).to receive(:find_each).and_yield(wsu)
      allow(wsu).to receive(:send).with(:map_user_to_workspace_in_freshid).and_return(nil)
    end

    it 'creates or updates workspace at FID and maps workspace users' do
      expect(workspace).to receive(:create_or_update_workspace_at_fid).with(no_args)
      expect(workspace).to receive(:save!)
      worker.send(:sync_workspaces_create_at_fid)
      expect(wsu).to have_received(:send).with(:map_user_to_workspace_in_freshid)
    end

    context 'when itsm_change_risk_mgmt? is true and workspace is non-global IT-like' do
      let(:itsm_change_risk_mgmt) { true }
      let(:workspace) do
        instance_double(
          Workspace,
          id: 101,
          display_id: 202,
          create_or_update_workspace_at_fid: nil,
          save!: true,
          inspect: 'ws',
          workspace_users: ws_users_relation,
          non_global_it_like_template?: true
        ).tap { |ws| allow(ws).to receive(:set_default_change_risk_threshold) }
      end

      it 'calls set_default_change_risk_threshold on the workspace' do
        expect(workspace).to receive(:set_default_change_risk_threshold)
        worker.send(:sync_workspaces_create_at_fid)
      end

      it 'saves the workspace after setting the threshold' do
        expect(workspace).to receive(:save!)
        worker.send(:sync_workspaces_create_at_fid)
      end
    end

    context 'when itsm_change_risk_mgmt? is false' do
      let(:itsm_change_risk_mgmt) { false }

      it 'does not call set_default_change_risk_threshold' do
        expect(workspace).not_to receive(:set_default_change_risk_threshold)
        worker.send(:sync_workspaces_create_at_fid)
      end
    end

    context 'when workspace is not non-global IT-like' do
      let(:itsm_change_risk_mgmt) { true }

      it 'does not call set_default_change_risk_threshold' do
        expect(workspace).not_to receive(:set_default_change_risk_threshold)
        worker.send(:sync_workspaces_create_at_fid)
      end
    end
  end

  describe '#sync_portal' do
    let(:main_portal) do
      instance_double(
        Portal,
        check_and_update_more_sso_configured: nil,
        sync_main_portal_to_fid: nil,
        add_msp_client_mapping: nil,
        clear_portal_specific_cache: nil,
        map_product_workspace_ids: nil,
        freshid_portal_api: 'portal-api-response',
        get_client_ids_from_display_ids: [99]
      )
    end

    before do
      allow(main_portal).to receive(:map_product_workspace_ids=)
    end

    it 'always runs SSO check and logs portal flags' do
      worker.send(:sync_portal)
      expect(main_portal).to have_received(:check_and_update_more_sso_configured)
      expect(Rails.logger).to have_received(:info).with(/false - false/)
      expect(Rails.logger).to have_received(:info).with(/End sync_portal/)
    end

    context 'when ESM multi-portal ITSM conditions apply' do
      let(:esm_multiple_portals_itsm) { true }
      let(:itsm) { true }

      it 'syncs the main portal to FreshID' do
        worker.send(:sync_portal)
        expect(main_portal).to have_received(:sync_main_portal_to_fid)
      end
    end

    context 'when MSP mode' do
      let(:msp) { true }
      let(:esm_multiple_portals_itsm) { false }
      let(:itsm) { false }
      let(:msp_client) { instance_double(Client, display_id: Client::MSP_CLIENT_DISPLAY_ID, id: 11) }
      let(:org_admin) { instance_double(User, email: 'admin@example.com') }
      let(:workspace_users_relation) { instance_double(ActiveRecord::Relation) }
      let(:ws_response) { double('WorkspaceUser', inspect: 'wsresp') }

      before do
        allow(clients_relation).to receive(:where).with(display_id: Client::MSP_CLIENT_DISPLAY_ID)
          .and_return(instance_double(ActiveRecord::Relation, first: msp_client))
        allow(users_relation).to receive(:find_by).with(email: 'admin@example.com').and_return(org_admin)
        allow(User).to receive(:current).and_return(nil)
        allow(org_admin).to receive(:workspace_users).and_return(workspace_users_relation)
        allow(workspace_users_relation).to receive(:create!).with(workspace_id: msp_client.display_id).and_return(ws_response)
        allow(org_admin).to receive(:map_workspace_to_freshid).with(msp_client.id)
      end

      it 'runs MSP-specific portal sync including workspace mapping and FreshID API' do
        worker.send(:sync_portal)
        expect(main_portal).to have_received(:sync_main_portal_to_fid)
        expect(main_portal).to have_received(:add_msp_client_mapping)
        expect(main_portal).to have_received(:clear_portal_specific_cache).with(main_portal, account)
        expect(org_admin).to have_received(:map_workspace_to_freshid).with(msp_client.id)
        expect(main_portal).to have_received(:map_product_workspace_ids=)
        expect(main_portal).to have_received(:freshid_portal_api).with('update_workspace_mapping')
      end

      context 'when org admin is User.current' do
        before do
          allow(User).to receive(:current).and_return(org_admin)
        end

        it 'uses User.current as org admin' do
          worker.send(:sync_portal)
          expect(workspace_users_relation).to have_received(:create!)
        end
      end

      context 'when RBAC platform integration is enabled' do
        let(:er_rbac_platform_integration) { true }

        it 'skips mapping workspace to FreshID' do
          worker.send(:sync_portal)
          expect(org_admin).not_to have_received(:map_workspace_to_freshid)
        end
      end
    end
  end

  describe '#sync_default_roles_to_fid' do
    let(:role) { instance_double(Role) }
    let(:roles_collection) { [role] }

    before do
      allow(role).to receive(:create_freshid_role)
    end

    context 'when RBAC platform integration is disabled' do
      it 'returns before syncing roles' do
        worker.send(:sync_default_roles_to_fid)
        expect(role).not_to have_received(:create_freshid_role)
      end
    end

    context 'when RBAC platform integration is enabled' do
      let(:er_rbac_platform_integration) { true }

      it 'creates each role in FreshID' do
        worker.send(:sync_default_roles_to_fid)
        expect(role).to have_received(:create_freshid_role)
      end
    end
  end

  describe '#sync_default_admin_user_role_to_fid' do
    let(:user_role) { instance_double(UserRole) }
    let(:org_admin_agent) { instance_double(Agent, sync_extensions_fid: nil) }
    let(:org_admin) { instance_double(User, user_roles: [user_role], agent: org_admin_agent) }
    let(:ws_privilege_sync_result) { double('WsPrivilegeSync', inspect: 'ws-priv-sync') }

    before do
      allow(users_relation).to receive(:find_by).with(email: 'admin@example.com').and_return(org_admin)
      allow(user_role).to receive(:create_freshid_user_role_mapping)
    end

    context 'when RBAC platform integration is disabled' do
      it 'does not sync user roles' do
        worker.send(:sync_default_admin_user_role_to_fid)
        expect(user_role).not_to have_received(:create_freshid_user_role_mapping)
      end
    end

    context 'when RBAC platform integration is enabled' do
      let(:er_rbac_platform_integration) { true }

      before do
        allow(WorkspacePrivilege).to receive(:sync_workspace_mappings_for_user).with(org_admin).and_return(ws_privilege_sync_result)
      end

      it 'creates FreshID mappings for each user role' do
        worker.send(:sync_default_admin_user_role_to_fid)
        expect(org_admin_agent).to have_received(:sync_extensions_fid).with(:create)
        expect(user_role).to have_received(:create_freshid_user_role_mapping)
      end

      context 'when workspace privilege sync completes' do
        it 'logs ws_response after WorkspacePrivilege.sync_workspace_mappings_for_user' do
          worker.send(:sync_default_admin_user_role_to_fid)

          expect(WorkspacePrivilege).to have_received(:sync_workspace_mappings_for_user).with(org_admin)
          expect(Rails.logger).to have_received(:info).with('ws_response: ws-priv-sync')
        end
      end

      context 'when mapping raises' do
        before do
          allow(user_role).to receive(:create_freshid_user_role_mapping).and_raise(StandardError, 'mapping failed')
        end

        it 'logs the error without raising' do
          expect { worker.send(:sync_default_admin_user_role_to_fid) }.not_to raise_error
          expect(Rails.logger).to have_received(:error).with(
            /Error occurred while syncing default admin user role to FID, Acc ID: #{account_id}, Msg: mapping failed/
          )
        end
      end
    end
  end

  describe '#current_user' do
    let(:org_admin) { instance_double(User) }

    before do
      allow(users_relation).to receive(:find_by).with(email: 'admin@example.com').and_return(org_admin)
    end

    it 'returns the user matching admin_email' do
      expect(worker.send(:current_user)).to eq(org_admin)
    end
  end
end
