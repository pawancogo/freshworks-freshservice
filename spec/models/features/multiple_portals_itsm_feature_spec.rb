# frozen_string_literal: true

require 'spec_helper'

RSpec.describe MultiplePortalsItsmFeature, type: :model do
  let(:feature) { described_class.new }
  let(:account) { instance_double(Account, id: 1) }
  let(:portals_relation) { instance_double(ActiveRecord::Relation) }
  let(:main_portal) { instance_double(Portal, id: 10) }

  before do
    allow(feature).to receive(:account).and_return(account)
    allow(account).to receive(:portals).and_return(portals_relation)
  end

  describe 'after_destroy callback condition' do
    before do
      allow(feature).to receive(:cleanup_portals)
      allow(feature).to receive(:reset_owner_association)
      allow(feature).to receive(:clear_features_from_cache)
      allow(feature).to receive(:destroy_dependant_features)
    end

    context 'when account is MSP-enabled' do
      before do
        allow(account).to receive(:msp_enabled?).and_return(true)
      end

      it 'does not trigger cleanup_portals' do
        feature.run_callbacks(:destroy)
        expect(feature).not_to have_received(:cleanup_portals)
      end
    end

    context 'when account is not MSP-enabled' do
      before do
        allow(account).to receive(:msp_enabled?).and_return(false)
      end

      it 'triggers cleanup_portals' do
        feature.run_callbacks(:destroy)
        expect(feature).to have_received(:cleanup_portals)
      end
    end
  end

  describe '#cleanup_portals (after_destroy callback)' do
    context 'when account has no portals' do
      before do
        allow(portals_relation).to receive(:count).and_return(0)
      end

      it 'skips cleanup entirely' do
        expect(account).not_to receive(:main_portal_from_cache)
        expect(SidekiqWorker).not_to receive(:enqueue)
        feature.send(:cleanup_portals)
      end
    end

    context 'when account has only one portal' do
      before do
        allow(portals_relation).to receive(:count).and_return(1)
      end

      it 'skips cleanup entirely' do
        expect(account).not_to receive(:main_portal_from_cache)
        expect(SidekiqWorker).not_to receive(:enqueue)
        feature.send(:cleanup_portals)
      end
    end

    context 'when account has no main portal' do
      before do
        allow(portals_relation).to receive(:count).and_return(3)
        allow(account).to receive(:main_portal_from_cache).and_return(nil)
      end

      it 'skips cleanup' do
        expect(SidekiqWorker).not_to receive(:enqueue)
        feature.send(:cleanup_portals)
      end
    end

    context 'when account has multiple portals and a main portal' do
      before do
        allow(portals_relation).to receive(:count).and_return(3)
        allow(account).to receive(:main_portal_from_cache).and_return(main_portal)
        allow(feature).to receive(:map_default_portal_to_all_workspaces)
        allow(feature).to receive(:reset_user_portal_mappings)
        allow(SidekiqWorker).to receive(:enqueue)
      end

      it 'maps default portal to all workspaces' do
        feature.send(:cleanup_portals)
        expect(feature).to have_received(:map_default_portal_to_all_workspaces).with(main_portal)
      end

      it 'resets user portal mappings' do
        feature.send(:cleanup_portals)
        expect(feature).to have_received(:reset_user_portal_mappings).with(main_portal)
      end

      it 'enqueues the cleanup worker' do
        feature.send(:cleanup_portals)
        expect(SidekiqWorker).to have_received(:enqueue).with(Portal::MultiplePortalsItsmCleanupWorker, {})
      end
    end

    context 'when an error occurs during cleanup' do
      before do
        allow(portals_relation).to receive(:count).and_return(3)
        allow(account).to receive(:main_portal_from_cache).and_return(main_portal)
        allow(feature).to receive(:map_default_portal_to_all_workspaces).and_raise(StandardError, 'unexpected error')
      end

      it 'rescues the error and logs it' do
        expect(Rails.logger).to receive(:error).with(/MultiplePortalsItsmFeature cleanup failed for account 1: unexpected error/)
        expect { feature.send(:cleanup_portals) }.not_to raise_error
      end
    end
  end

  describe '#map_default_portal_to_all_workspaces' do
    let(:portal_setting_type_id) { 5 }
    let(:settings_relation) { instance_double(ActiveRecord::Relation) }

    before do
      stub_const('WorkspaceSharedSetting::SETTING_MODEL_MAP', { Portal => portal_setting_type_id })
      stub_const('Workspace::GLOBAL_WORKSPACE_DISPLAY_ID', 0)
      allow(WorkspaceSharedSetting).to receive(:where).with(
        account_id: account.id,
        setting_type_id: portal_setting_type_id,
        setting_id: main_portal.id
      ).and_return(settings_relation)
    end

    context 'when an existing setting exists for the main portal' do
      let(:first_setting) { instance_double(WorkspaceSharedSetting, id: 100) }
      let(:where_chain) { instance_double(ActiveRecord::QueryMethods::WhereChain) }
      let(:remaining_settings) { instance_double(ActiveRecord::Relation) }

      before do
        allow(settings_relation).to receive(:first).and_return(first_setting)
        allow(first_setting).to receive(:update!).with(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        allow(settings_relation).to receive(:where).with(no_args).and_return(where_chain)
        allow(where_chain).to receive(:not).with(id: first_setting.id).and_return(remaining_settings)
        allow(remaining_settings).to receive(:delete_all)
      end

      it 'updates the first setting to global workspace' do
        feature.send(:map_default_portal_to_all_workspaces, main_portal)
        expect(first_setting).to have_received(:update!).with(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      end

      it 'deletes all other settings for the main portal' do
        feature.send(:map_default_portal_to_all_workspaces, main_portal)
        expect(where_chain).to have_received(:not).with(id: first_setting.id)
        expect(remaining_settings).to have_received(:delete_all)
      end
    end

    context 'when no existing setting exists for the main portal' do
      before do
        allow(settings_relation).to receive(:first).and_return(nil)
        allow(WorkspaceSharedSetting).to receive(:create!)
      end

      it 'creates a new global workspace setting' do
        feature.send(:map_default_portal_to_all_workspaces, main_portal)
        expect(WorkspaceSharedSetting).to have_received(:create!).with(
          account_id: account.id,
          workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
          setting_type_id: portal_setting_type_id,
          setting_id: main_portal.id
        )
      end
    end

    context 'when an error occurs' do
      before do
        allow(settings_relation).to receive(:first).and_raise(StandardError, 'db error')
      end

      it 'rescues the error and logs it' do
        expect(Rails.logger).to receive(:error).with(/error mapping default portal to all workspaces/)
        expect { feature.send(:map_default_portal_to_all_workspaces, main_portal) }.not_to raise_error
      end
    end
  end

  describe '#reset_user_portal_mappings' do
    context 'when main_portal is nil' do
      it 'short-circuits via safe navigation and does nothing' do
        expect { feature.send(:reset_user_portal_mappings, nil) }.not_to raise_error
      end
    end

    context 'when the main portal has no login config' do
      before do
        allow(main_portal).to receive(:login_config).and_return(nil)
      end

      it 'does not attempt to update login config' do
        expect { feature.send(:reset_user_portal_mappings, main_portal) }.not_to raise_error
      end
    end

    context 'when login config login_type is not specific' do
      let(:login_config) { instance_double(Portal::LoginConfig) }

      before do
        allow(main_portal).to receive(:login_config).and_return(login_config)
        allow(login_config).to receive(:login_type_specific?).and_return(false)
      end

      it 'does not update login config' do
        expect(login_config).not_to receive(:update!)
        feature.send(:reset_user_portal_mappings, main_portal)
      end
    end

    context 'when login config login_type is specific' do
      let(:login_config) { instance_double(Portal::LoginConfig) }

      before do
        allow(main_portal).to receive(:login_config).and_return(login_config)
        allow(login_config).to receive(:login_type_specific?).and_return(true)
        allow(login_config).to receive(:update!)
      end

      it 'updates login_type to all and clears login_configs' do
        feature.send(:reset_user_portal_mappings, main_portal)
        expect(login_config).to have_received(:update!).with(
          login_type: Portal::LoginConfig::LOGIN_TYPES[:all],
          login_configs: {}
        )
      end
    end

    context 'when an error occurs' do
      before do
        allow(main_portal).to receive(:login_config).and_raise(StandardError, 'config error')
      end

      it 'rescues the error and logs it' do
        expect(Rails.logger).to receive(:error).with(/error resetting user portal mappings/)
        expect { feature.send(:reset_user_portal_mappings, main_portal) }.not_to raise_error
      end
    end
  end
end
