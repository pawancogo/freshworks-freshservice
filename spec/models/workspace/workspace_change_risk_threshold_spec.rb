# frozen_string_literal: false
require 'spec_helper'

RSpec.describe Workspace, type: :model do
  include WorkspaceHelper
  include WorkspacesHelper
  include EmailHelper
  include UsersHelper
  include RolesHelper
  include BusinessRuleHelper
  include Itil::ChangeHelper
  include ActiveSupport::Testing::TimeHelpers

  describe '#change_risk_threshold' do
    let(:workspace) { create_workspaces }
    let(:default_mapping) { ::Workspace::Constants::DEFAULT_CHANGE_RISK_MAPPING }

    before do
      stub_request(:any, /fs-attachment-test.s3.amazonaws.com/).to_return(status: 200, body: '', headers: {})

      allow_any_instance_of(Workspace).to receive(:populate_ws_inline_seed)
      allow_any_instance_of(Workspace).to receive(:populate_global_ws_inline_seed)
      allow_any_instance_of(Workspace).to receive(:populate_blank_ws_seed)
      allow_any_instance_of(Workspace).to receive(:seed_fixtures)
      allow_any_instance_of(Workspace).to receive(:create_or_update_workspace_at_fid)
      allow_any_instance_of(Workspace).to receive(:sync_associated_records_to_central)
      allow_any_instance_of(Workspace).to receive(:seed_workspace_admin_role)
      allow_any_instance_of(Workspace).to receive(:workspace_created_admin_notification)
      allow_any_instance_of(Workspace).to receive(:update_workspace_settings)
    end

    it 'returns change_risk_mapping from preferences when set' do
      custom_mapping = { 1 => [0, 30], 2 => [31, 60], 3 => [61, 80], 4 => [81, 100] }
      workspace.update_column(:preferences, (workspace.preferences || {}).merge(change_risk_mapping: custom_mapping))
      workspace.reload
      expect(workspace.change_risk_threshold).to eq(custom_mapping)
    end

    it 'returns default mapping when change_risk_mapping is not set in preferences' do
      workspace.update_column(:preferences, (workspace.preferences || {}).except(:change_risk_mapping))
      workspace.reload
      expect(workspace.change_risk_threshold).to eq(default_mapping)
    end
  end

  describe '#set_default_change_risk_threshold (before_create callback)' do
    let(:default_mapping) { ::Workspace::Constants::DEFAULT_CHANGE_RISK_MAPPING }

    before do
      stub_request(:any, /fs-attachment-test.s3.amazonaws.com/).to_return(status: 200, body: '', headers: {})
    end

    it 'merges the default change_risk_mapping into preferences' do
      workspace = @account.workspaces.new(
        name: "Risk threshold test #{SecureRandom.hex(4)}",
        template_type: Workspace::TEMPLATE_TYPE[:it],
        state: Workspace::WORKSPACE_STATE[:active],
        display_id: FactoryBot.generate(:workspace_helper_display_id)
      )
      workspace.send(:set_default_change_risk_threshold)
      expect(workspace.preferences[:change_risk_mapping]).to eq(default_mapping)
    end

    it 'preserves existing preferences when merging' do
      workspace = @account.workspaces.new(
        name: "Risk threshold test #{SecureRandom.hex(4)}",
        template_type: Workspace::TEMPLATE_TYPE[:it],
        state: Workspace::WORKSPACE_STATE[:active],
        display_id: FactoryBot.generate(:workspace_helper_display_id),
        preferences: { some_other_key: 'value' }
      )
      workspace.send(:set_default_change_risk_threshold)
      expect(workspace.preferences[:some_other_key]).to eq('value')
      expect(workspace.preferences[:change_risk_mapping]).to eq(default_mapping)
    end

    it 'handles nil preferences gracefully' do
      workspace = @account.workspaces.new(
        name: "Risk threshold test #{SecureRandom.hex(4)}",
        template_type: Workspace::TEMPLATE_TYPE[:it],
        state: Workspace::WORKSPACE_STATE[:active],
        display_id: FactoryBot.generate(:workspace_helper_display_id),
        preferences: nil
      )
      workspace.send(:set_default_change_risk_threshold)
      expect(workspace.preferences[:change_risk_mapping]).to eq(default_mapping)
    end
  end

  describe 'before_create :set_default_change_risk_threshold callback guard (line 103)' do
    let(:default_mapping) { ::Workspace::Constants::DEFAULT_CHANGE_RISK_MAPPING }

    before do
      stub_request(:any, /fs-attachment-test.s3.amazonaws.com/).to_return(status: 200, body: '', headers: {})
      allow(Account.current).to receive(:itsm_change_risk_mgmt?).and_return(risk_mgmt_enabled)
      allow(Account.current).to receive(:aloha_signup?).and_return(er_aloha)

      allow_any_instance_of(Workspace).to receive(:populate_ws_inline_seed)
      allow_any_instance_of(Workspace).to receive(:populate_global_ws_inline_seed)
      allow_any_instance_of(Workspace).to receive(:populate_blank_ws_seed)
      allow_any_instance_of(Workspace).to receive(:seed_fixtures)
      allow_any_instance_of(Workspace).to receive(:create_or_update_workspace_at_fid)
      allow_any_instance_of(Workspace).to receive(:sync_associated_records_to_central)
      allow_any_instance_of(Workspace).to receive(:seed_workspace_admin_role)
      allow_any_instance_of(Workspace).to receive(:workspace_created_admin_notification)
      allow_any_instance_of(Workspace).to receive(:update_workspace_settings)
    end

    around do |example|
      previous_aloha = RequestStore.store[:aloha_signup]
      example.run
    ensure
      if previous_aloha.nil?
        RequestStore.store.delete(:aloha_signup)
      else
        RequestStore.store[:aloha_signup] = previous_aloha
      end
    end

    let(:risk_mgmt_enabled) { true }
    let(:er_aloha) { false }

    context 'when risk_mgmt enabled, not aloha, and non-global IT-like template' do
      before { RequestStore.store[:aloha_signup] = false }

      it 'sets default change_risk_mapping on create' do
        workspace = @account.workspaces.create!(
          name: "Callback test #{SecureRandom.hex(4)}",
          template_type: Workspace::TEMPLATE_TYPE[:it],
          state: Workspace::WORKSPACE_STATE[:active],
          display_id: FactoryBot.generate(:workspace_helper_display_id)
        )
        expect(workspace.preferences[:change_risk_mapping]).to eq(default_mapping)
      end
    end

    context 'when aloha_signup is true in RequestStore' do
      let(:er_aloha) { true }

      before { RequestStore.store[:aloha_signup] = true }

      it 'does NOT invoke set_default_change_risk_threshold' do
        expect_any_instance_of(Workspace).not_to receive(:set_default_change_risk_threshold)
        @account.workspaces.create!(
          name: "Aloha skip test #{SecureRandom.hex(4)}",
          template_type: Workspace::TEMPLATE_TYPE[:it],
          state: Workspace::WORKSPACE_STATE[:active],
          display_id: FactoryBot.generate(:workspace_helper_display_id)
        )
      end
    end

    context 'when er_aloha_signup? is true' do
      let(:er_aloha) { true }

      before { RequestStore.store[:aloha_signup] = false }

      it 'does NOT invoke set_default_change_risk_threshold' do
        expect_any_instance_of(Workspace).not_to receive(:set_default_change_risk_threshold)
        @account.workspaces.create!(
          name: "Er aloha skip test #{SecureRandom.hex(4)}",
          template_type: Workspace::TEMPLATE_TYPE[:it],
          state: Workspace::WORKSPACE_STATE[:active],
          display_id: FactoryBot.generate(:workspace_helper_display_id)
        )
      end
    end

    context 'when itsm_change_risk_mgmt? is false' do
      let(:risk_mgmt_enabled) { false }

      before { RequestStore.store[:aloha_signup] = false }

      it 'does NOT invoke set_default_change_risk_threshold' do
        expect_any_instance_of(Workspace).not_to receive(:set_default_change_risk_threshold)
        @account.workspaces.create!(
          name: "Risk disabled test #{SecureRandom.hex(4)}",
          template_type: Workspace::TEMPLATE_TYPE[:it],
          state: Workspace::WORKSPACE_STATE[:active],
          display_id: FactoryBot.generate(:workspace_helper_display_id)
        )
      end
    end

    context 'when non_global_it_like_template? is false (non-IT workspace)' do
      before { RequestStore.store[:aloha_signup] = false }

      it 'does not set change_risk_mapping for an HR workspace' do
        workspace = @account.workspaces.create!(
          name: "HR no risk #{SecureRandom.hex(4)}",
          template_type: Workspace::TEMPLATE_TYPE[:hr],
          state: Workspace::WORKSPACE_STATE[:active],
          display_id: FactoryBot.generate(:workspace_helper_display_id)
        )
        expect(workspace.preferences).not_to include(:change_risk_mapping)
      end
    end

    context 'when aloha_signup is true (state verification)' do
      let(:er_aloha) { true }

      before { RequestStore.store[:aloha_signup] = true }

      it 'does not set change_risk_mapping' do
        workspace = @account.workspaces.create!(
          name: "Aloha state test #{SecureRandom.hex(4)}",
          template_type: Workspace::TEMPLATE_TYPE[:it],
          state: Workspace::WORKSPACE_STATE[:active],
          display_id: FactoryBot.generate(:workspace_helper_display_id)
        )
        expect(workspace.preferences).not_to include(:change_risk_mapping)
      end
    end

    context 'when itsm_change_risk_mgmt? is false (state verification)' do
      let(:risk_mgmt_enabled) { false }

      before { RequestStore.store[:aloha_signup] = false }

      it 'does not set change_risk_mapping' do
        workspace = @account.workspaces.create!(
          name: "Risk off state test #{SecureRandom.hex(4)}",
          template_type: Workspace::TEMPLATE_TYPE[:it],
          state: Workspace::WORKSPACE_STATE[:active],
          display_id: FactoryBot.generate(:workspace_helper_display_id)
        )
        expect(workspace.preferences).not_to include(:change_risk_mapping)
      end
    end

    context 'when workspace is global (non_global_it_like_template? is false)' do
      before { RequestStore.store[:aloha_signup] = false }

      it 'does not set change_risk_mapping for a global workspace' do
        workspace = @account.workspaces.create!(
          name: "Global skip risk #{SecureRandom.hex(4)}",
          template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE,
          state: Workspace::WORKSPACE_STATE[:active],
          display_id: FactoryBot.generate(:workspace_helper_display_id)
        )
        expect(workspace.preferences).not_to include(:change_risk_mapping)
      end
    end

    context 'when blank_template with IT business_function (it_like_template? via blank path)' do
      before { RequestStore.store[:aloha_signup] = false }

      it 'sets default change_risk_mapping' do
        workspace = @account.workspaces.create!(
          name: "Blank IT risk #{SecureRandom.hex(4)}",
          template_type: Workspace::TEMPLATE_TYPE[:blank_template],
          state: Workspace::WORKSPACE_STATE[:active],
          display_id: FactoryBot.generate(:workspace_helper_display_id),
          preferences: { business_function: Group::BUSINESS_FUNCTION_SIGNUP_MAPPING[:it] }
        )
        expect(workspace.preferences[:change_risk_mapping]).to eq(default_mapping)
      end
    end

    context 'when blank_template with non-IT business_function' do
      before { RequestStore.store[:aloha_signup] = false }

      it 'does not set change_risk_mapping' do
        workspace = @account.workspaces.create!(
          name: "Blank HR risk #{SecureRandom.hex(4)}",
          template_type: Workspace::TEMPLATE_TYPE[:blank_template],
          state: Workspace::WORKSPACE_STATE[:active],
          display_id: FactoryBot.generate(:workspace_helper_display_id),
          preferences: { business_function: Group::BUSINESS_FUNCTION_SIGNUP_MAPPING[:hr] }
        )
        expect(workspace.preferences).not_to include(:change_risk_mapping)
      end
    end

    context 'when both aloha_signup and er_aloha_signup? are true' do
      let(:er_aloha) { true }

      before { RequestStore.store[:aloha_signup] = true }

      it 'does not set change_risk_mapping' do
        workspace = @account.workspaces.create!(
          name: "Both aloha skip #{SecureRandom.hex(4)}",
          template_type: Workspace::TEMPLATE_TYPE[:it],
          state: Workspace::WORKSPACE_STATE[:active],
          display_id: FactoryBot.generate(:workspace_helper_display_id)
        )
        expect(workspace.preferences).not_to include(:change_risk_mapping)
      end
    end
  end

  describe 'after_create :populate_ws_inline_seed callback guard (line 104)' do
    before do
      stub_request(:any, /fs-attachment-test.s3.amazonaws.com/).to_return(status: 200, body: '', headers: {})

      allow_any_instance_of(Workspace).to receive(:populate_global_ws_inline_seed)
      allow_any_instance_of(Workspace).to receive(:populate_blank_ws_seed)
      allow_any_instance_of(Workspace).to receive(:seed_fixtures)
      allow_any_instance_of(Workspace).to receive(:create_or_update_workspace_at_fid)
      allow_any_instance_of(Workspace).to receive(:sync_associated_records_to_central)
      allow_any_instance_of(Workspace).to receive(:seed_workspace_admin_role)
      allow_any_instance_of(Workspace).to receive(:workspace_created_admin_notification)
      allow_any_instance_of(Workspace).to receive(:update_workspace_settings)
    end

    context 'when workspace is global' do
      it 'does not invoke populate_ws_inline_seed' do
        expect_any_instance_of(Workspace).not_to receive(:populate_ws_inline_seed)
        @account.workspaces.create!(
          name: "Global ws seed skip #{SecureRandom.hex(4)}",
          template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE,
          state: Workspace::WORKSPACE_STATE[:active],
          display_id: FactoryBot.generate(:workspace_helper_display_id)
        )
      end
    end

    context 'when workspace is not global' do
      it 'invokes populate_ws_inline_seed' do
        expect_any_instance_of(Workspace).to receive(:populate_ws_inline_seed)
        @account.workspaces.create!(
          name: "Non-global ws seed #{SecureRandom.hex(4)}",
          template_type: Workspace::TEMPLATE_TYPE[:it],
          state: Workspace::WORKSPACE_STATE[:active],
          display_id: FactoryBot.generate(:workspace_helper_display_id)
        )
      end
    end
  end

  describe 'MSP mode: ITSM callbacks on lines 103-104 do not fire', account_mode: :msp do
    before do
      stub_request(:any, /fs-attachment-test.s3.amazonaws.com/).to_return(status: 200, body: '', headers: {})

      allow_any_instance_of(Workspace).to receive(:populate_global_ws_inline_seed)
      allow_any_instance_of(Workspace).to receive(:populate_blank_ws_seed)
      allow_any_instance_of(Workspace).to receive(:create_or_update_workspace_at_fid)
      allow_any_instance_of(Workspace).to receive(:sync_associated_records_to_central)
    end

    context 'line 103: set_default_change_risk_threshold' do
      it 'does not invoke set_default_change_risk_threshold for an IT workspace' do
        expect_any_instance_of(Workspace).not_to receive(:set_default_change_risk_threshold)
        @account.workspaces.create!(
          name: "MSP no risk seed #{SecureRandom.hex(4)}",
          template_type: Workspace::TEMPLATE_TYPE[:it],
          state: Workspace::WORKSPACE_STATE[:active],
          display_id: FactoryBot.generate(:workspace_helper_display_id)
        )
      end

      it 'does not set change_risk_mapping in preferences' do
        workspace = @account.workspaces.create!(
          name: "MSP no risk prefs #{SecureRandom.hex(4)}",
          template_type: Workspace::TEMPLATE_TYPE[:it],
          state: Workspace::WORKSPACE_STATE[:active],
          display_id: FactoryBot.generate(:workspace_helper_display_id)
        )
        expect(workspace.preferences).not_to include(:change_risk_mapping)
      end
    end

    context 'line 104: populate_ws_inline_seed' do
      it 'does not invoke populate_ws_inline_seed for a non-global workspace' do
        expect_any_instance_of(Workspace).not_to receive(:populate_ws_inline_seed)
        @account.workspaces.create!(
          name: "MSP no inline seed #{SecureRandom.hex(4)}",
          template_type: Workspace::TEMPLATE_TYPE[:it],
          state: Workspace::WORKSPACE_STATE[:active],
          display_id: FactoryBot.generate(:workspace_helper_display_id)
        )
      end
    end
  end

  describe 'after_create :populate_global_ws_inline_seed callback guard (line 105)' do
    before do
      stub_request(:any, /fs-attachment-test.s3.amazonaws.com/).to_return(status: 200, body: '', headers: {})

      allow_any_instance_of(Workspace).to receive(:populate_ws_inline_seed)
      allow_any_instance_of(Workspace).to receive(:populate_blank_ws_seed)
      allow_any_instance_of(Workspace).to receive(:seed_fixtures)
      allow_any_instance_of(Workspace).to receive(:create_or_update_workspace_at_fid)
      allow_any_instance_of(Workspace).to receive(:sync_associated_records_to_central)
      allow_any_instance_of(Workspace).to receive(:seed_workspace_admin_role)
      allow_any_instance_of(Workspace).to receive(:workspace_created_admin_notification)
      allow_any_instance_of(Workspace).to receive(:update_workspace_settings)
    end

    context 'when global workspace and itsm_change_risk_mgmt? is true' do
      before do
        allow(Account.current).to receive(:itsm_change_risk_mgmt?).and_return(true)
      end

      it 'invokes populate_global_ws_inline_seed' do
        expect_any_instance_of(Workspace).to receive(:populate_global_ws_inline_seed)
        @account.workspaces.create!(
          name: "Global risk seed #{SecureRandom.hex(4)}",
          template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE,
          state: Workspace::WORKSPACE_STATE[:active],
          display_id: FactoryBot.generate(:workspace_helper_display_id)
        )
      end
    end

    context 'when global workspace and itsm_change_risk_mgmt? is false' do
      before do
        allow(Account.current).to receive(:itsm_change_risk_mgmt?).and_return(false)
      end

      it 'does not invoke populate_global_ws_inline_seed' do
        expect_any_instance_of(Workspace).not_to receive(:populate_global_ws_inline_seed)
        @account.workspaces.create!(
          name: "Global no risk #{SecureRandom.hex(4)}",
          template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE,
          state: Workspace::WORKSPACE_STATE[:active],
          display_id: FactoryBot.generate(:workspace_helper_display_id)
        )
      end
    end

    context 'when non-global workspace and itsm_change_risk_mgmt? is true' do
      before do
        allow(Account.current).to receive(:itsm_change_risk_mgmt?).and_return(true)
      end

      it 'does not invoke populate_global_ws_inline_seed' do
        expect_any_instance_of(Workspace).not_to receive(:populate_global_ws_inline_seed)
        @account.workspaces.create!(
          name: "Non-global skip #{SecureRandom.hex(4)}",
          template_type: Workspace::TEMPLATE_TYPE[:it],
          state: Workspace::WORKSPACE_STATE[:active],
          display_id: FactoryBot.generate(:workspace_helper_display_id)
        )
      end
    end
  end

  describe '#populate_global_ws_inline_seed' do
    let(:default_mapping) { ::Workspace::Constants::DEFAULT_CHANGE_RISK_MAPPING }
    let(:global_workspace) do
      @account.workspaces.find_by(display_id: ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    end

    before do
      stub_request(:any, /fs-attachment-test.s3.amazonaws.com/).to_return(status: 200, body: '', headers: {})
      global_workspace.make_current
    end

    context 'when change_risk_mapping is not set' do
      before do
        global_workspace.update_column(:preferences,
          (global_workspace.preferences || {}).except(:change_risk_mapping))
      end

      it 'sets the default change_risk_mapping' do
        global_workspace.send(:populate_global_ws_inline_seed)
        global_workspace.reload
        expect(global_workspace.preferences[:change_risk_mapping]).to eq(default_mapping)
      end

      it 'preserves other existing preferences' do
        global_workspace.update_column(:preferences, { other_key: 'val' })
        global_workspace.send(:populate_global_ws_inline_seed)
        global_workspace.reload
        expect(global_workspace.preferences[:other_key]).to eq('val')
        expect(global_workspace.preferences[:change_risk_mapping]).to eq(default_mapping)
      end
    end

    context 'when change_risk_mapping is already set' do
      let(:custom_mapping) { { 1 => [0, 30], 2 => [31, 60], 3 => [61, 80], 4 => [81, 100] } }

      before do
        global_workspace.update_column(:preferences,
          (global_workspace.preferences || {}).merge(change_risk_mapping: custom_mapping))
      end

      it 'does not overwrite the existing mapping' do
        global_workspace.send(:populate_global_ws_inline_seed)
        global_workspace.reload
        expect(global_workspace.preferences[:change_risk_mapping]).to eq(custom_mapping)
      end
    end

    context 'when preferences is nil (safe navigation &. branch)' do
      it 'does not return early and seeds the default mapping' do
        allow(global_workspace).to receive(:preferences).and_return(nil)
        expect(global_workspace).to receive(:update_column).with(
          :preferences, { change_risk_mapping: default_mapping }
        )
        global_workspace.send(:populate_global_ws_inline_seed)
      end
    end
  end
end
