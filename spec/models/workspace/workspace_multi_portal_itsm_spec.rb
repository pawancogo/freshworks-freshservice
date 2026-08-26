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

  def stub_non_portal_workspace_create_callbacks(workspace)
    allow(workspace).to receive(:populate_ws_inline_seed)
    allow(workspace).to receive(:populate_blank_ws_seed)
    allow(workspace).to receive(:run_multi_workspace_migration)
  end

  # Avoid WorkspacesHelper#create_workspace (priority matrix, ticket fields, ticket types);
  # those are unnecessary for portal-presence validation and dominate runtime (~3s/example).
  def create_workspace_for_portal_presence_validation!(acc)
    ws = acc.workspaces.build(
      name: "Portal presence #{SecureRandom.hex(4)}",
      template_type: Workspace::TEMPLATE_TYPE[:legal],
      state: Workspace::WORKSPACE_STATE[:active],
      display_id: FactoryBot.generate(:workspace_helper_display_id)
    )
    stub_non_portal_workspace_create_callbacks(ws)
    ws.save!
    # Callbacks during save may call portal_ids_with_global_mapping before associate_default_portal
    # runs; that memoizes []. Clear so later validation / mappings see the real DB state.
    ws.instance_variable_set(:@portal_ids_with_global_mapping, nil)
    ws
  end

  describe '.dropdown_choices_by_privilege' do
    let(:relation_double) { double('relation', order_by: nil) }

    before do
      allow(relation_double).to receive(:order_by).with('position').and_return(relation_double)
      allow(relation_double).to receive(:from_portal_workspaces).and_return(relation_double)
      allow(Workspace).to receive(:get_workspaces).and_return(relation_double)
      allow(Workspace).to receive(:collect_workspace_choices).and_return([])
    end

    it 'does not call from_portal_workspaces when restrict_to_portal is false' do
      expect(relation_double).not_to receive(:from_portal_workspaces)
      Workspace.dropdown_choices_by_privilege([], true, false, true, restrict_to_portal: false)
    end

    it 'calls from_portal_workspaces when restrict_to_portal is true' do
      expect(relation_double).to receive(:from_portal_workspaces).and_return(relation_double)
      Workspace.dropdown_choices_by_privilege([], true, false, true, restrict_to_portal: true)
    end
  end

  describe '#associate_default_portal', account_mode: :itsm do
    let(:account) { @account.make_current }
    let(:workspace) { Workspace.new(name: "Test Workspace #{Time.zone.now}", template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:active], account_id: account.id) }
    let(:default_portal) { account.main_portal_from_cache }
    let(:created_by) { account.users.first&.id || 1 }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:main_portal_from_cache).and_return(default_portal)
      allow(account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      stub_request(:any, /fs-attachment-test.s3.amazonaws.com/).to_return(status: 200, body: '', headers: {})
    end

    context 'when workspace is created' do
      context 'and workspace has no portal association' do
        context 'and default portal does not have global workspace mapping' do
          before do
            allow(default_portal.workspaces).to receive(:exists?).with(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).and_return(false)
            stub_non_portal_workspace_create_callbacks(workspace)
          end

          it 'associates the default portal to the workspace' do
            workspace.save!
            # Clear memoization to get fresh results after save
            workspace.instance_variable_set(:@portal_ids_with_global_mapping, nil)
            # Reload to ensure we get the latest associations
            workspace.reload
            expect(workspace.portal_ids_with_global_mapping).to include(default_portal.id)
          end
        end

        context 'and default portal already has global workspace mapping' do
          before do
            WorkspaceSharedSetting.find_or_create_by!(
              account_id: account.id,
              workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
              setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal],
              setting_id: default_portal.id
            ) { |s| s.created_by = created_by }
            stub_non_portal_workspace_create_callbacks(workspace)
          end

          it 'does not associate the default portal' do
            workspace.name = 'other'
            workspace.save!
            direct_mappings = WorkspaceSharedSetting.where(
              account_id: account.id,
              workspace_id: workspace.display_id,
              setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal],
              setting_id: default_portal.id,
              created_by: created_by
            )
            expect(direct_mappings).to be_empty
          end
        end
      end
    end

    context 'when workspace already has a portal association' do
      it 'skips default portal association' do
        allow(workspace).to receive(:portal).and_return(default_portal)
        expect(workspace).not_to receive(:create_portal_setting)
        workspace.send(:associate_default_portal)
      end
    end

    context 'when main_portal_from_cache returns nil' do
      it 'does not attempt to create portal setting' do
        allow(workspace).to receive(:portal).and_return(nil)
        allow(account).to receive(:main_portal_from_cache).and_return(nil)
        expect(workspace).not_to receive(:create_portal_setting)
        workspace.send(:associate_default_portal)
      end
    end

    context 'when User.current is nil' do
      it 'creates portal setting with created_by as nil' do
        allow(workspace).to receive(:portal).and_return(nil)
        allow(default_portal).to receive(:workspaces).and_return(Workspace.none)
        User.current = nil

        expect(workspace).to receive(:create_portal_setting).with(
          setting_id: default_portal.id,
          created_by: nil
        )
        workspace.send(:associate_default_portal)
      end
    end
  end

  describe '#validate_portal_presence', account_mode: :itsm do
    let(:account) { @account.make_current }
    let(:workspace) { create_workspace_for_portal_presence_validation!(account) }
    let(:default_portal) { account.main_portal_from_cache }
    let(:created_by) { account.users.first&.id || 1 }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:esm_multiple_portals_itsm?).and_return(true)
      stub_request(:any, /fs-attachment-test.s3.amazonaws.com/).to_return(status: 200, body: '', headers: {})
    end

    context 'when workspace has direct portal mapping' do

      before do
        # Use find_or_create_by to avoid duplicates (associate_default_portal may have already created an entry)
        WorkspaceSharedSetting.find_or_create_by!(
          account_id: account.id,
          workspace_id: workspace.display_id,
          setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal],
          setting_id: default_portal.id
        ) do |setting|
          setting.created_by = created_by
        end
      end

      it 'does not add validation error' do
        workspace.validate
        expect(workspace.errors[:base]).to be_empty
      end
    end

    context 'when workspace has portal via global mapping' do

      before do
        # Use find_or_create_by to avoid duplicates
        WorkspaceSharedSetting.find_or_create_by!(
          account_id: account.id,
          workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
          setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal],
          setting_id: default_portal.id
        ) do |setting|
          setting.created_by = created_by
        end
      end

      it 'does not add validation error' do
        workspace.validate
        expect(workspace.errors[:base]).to be_empty
      end
    end

    context 'when workspace has no portal mapping' do
      before do
        @account.make_current
        WorkspaceSharedSetting.where(
          workspace_id: [workspace.display_id, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID],
          setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal]
        ).delete_all
        workspace.reload
        workspace.instance_variable_set(:@portal_ids_with_global_mapping, nil)
      end

      it 'adds validation error' do
        workspace.validate
        expect(workspace.errors[:base]).to include('ITSM workspace must have at least one portal')
      end
    end

    context 'when workspace is global workspace' do
      let(:workspace) { account.global_workspace_from_cache }

      it 'skips validation' do
        expect(workspace).not_to receive(:validate_portal_presence)
      end
    end

    context 'when workspace is new record' do
      let(:workspace) { Workspace.new(name: "Test #{Time.zone.now}", template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:active], account_id: account.id) }

      it 'skips validation' do
        expect(workspace).not_to receive(:validate_portal_presence)
      end
    end
  end

  describe '#delete_workspace_shared_settings', account_mode: :itsm do
    let(:account) { @account.make_current }
    let(:workspace) { create_workspace({}) }
    let(:portal) { account.main_portal_from_cache }
    let(:created_by) { account.users.first&.id || 1 }

    before do
      allow(Account).to receive(:current).and_return(account)
      stub_request(:any, /fs-attachment-test.s3.amazonaws.com/).to_return(status: 200, body: '', headers: {})
      WorkspaceSharedSetting.find_or_create_by!(
        account_id: account.id,
        workspace_id: workspace.display_id,
        setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal],
        setting_id: portal.id
      ) do |setting|
        setting.created_by = created_by
      end
    end

    it 'deletes all workspace_shared_settings' do
      expect { workspace.send(:delete_workspace_shared_settings) }.to change { WorkspaceSharedSetting.where(workspace_id: workspace.display_id).count }.to(0)
    end
  end

  describe '.from_portal_workspaces_itsm' do
    let(:account) { @account.make_current }
    let(:portal) { account.main_portal }

    before do
      allow(Portal).to receive(:current_or_main).and_return(portal)
    end

    context 'when esm_multiple_portals_itsm? is false' do
      before do
        allow(account).to receive(:esm_multiple_portals_itsm?).and_return(false)
        allow(account).to receive(:msp_enabled?).and_return(false)
      end

      it 'returns all workspaces without filtering' do
        result = Workspace.from_portal_workspaces_itsm
        expect(result.to_sql).not_to include('display_id')
      end
    end

    context 'when msp_enabled? is true' do
      before do
        allow(account).to receive(:esm_multiple_portals_itsm?).and_return(true)
        allow(account).to receive(:msp_enabled?).and_return(true)
      end

      it 'returns all workspaces without filtering' do
        result = Workspace.from_portal_workspaces_itsm
        expect(result.to_sql).not_to include('display_id')
      end
    end

    context 'when all_workspaces_mapped? is true' do
      before do
        allow(account).to receive(:esm_multiple_portals_itsm?).and_return(true)
        allow(account).to receive(:msp_enabled?).and_return(false)
        allow(portal).to receive(:all_workspaces_mapped?).and_return(true)
      end

      it 'returns all workspaces without filtering' do
        result = Workspace.from_portal_workspaces_itsm
        expect(result.to_sql).not_to include('display_id')
      end
    end

    context 'when portal has specific workspaces mapped' do
      let(:mapped_ids) { [1, 2] }

      before do
        allow(account).to receive(:esm_multiple_portals_itsm?).and_return(true)
        allow(account).to receive(:msp_enabled?).and_return(false)
        allow(portal).to receive(:all_workspaces_mapped?).and_return(false)
        allow(portal).to receive(:workspace_display_ids).and_return(mapped_ids)
      end

      it 'filters workspaces by display_id' do
        sql = Workspace.from_portal_workspaces_itsm.to_sql
        expect(sql).to include('display_id')
      end
    end
  end

  describe '.dropdown_choices_for_portal with restrict_to_portal' do
    let(:relation_double) { double('relation') }

    before do
      allow(relation_double).to receive(:order_by).with('position').and_return(relation_double)
      allow(relation_double).to receive(:from_portal_workspaces).and_return(relation_double)
      allow(Workspace).to receive(:get_workspaces).and_return(relation_double)
      allow(Workspace).to receive(:collect_workspace_choices).and_return([['Test WS', 1]])
    end

    it 'applies from_portal_workspaces scope when restrict_to_portal is true' do
      expect(relation_double).to receive(:from_portal_workspaces).and_return(relation_double)
      Workspace.dropdown_choices_for_portal(nil, restrict_to_portal: true)
    end

    it 'does not apply from_portal_workspaces scope when restrict_to_portal is false' do
      expect(relation_double).not_to receive(:from_portal_workspaces)
      Workspace.dropdown_choices_for_portal(nil, restrict_to_portal: false)
    end
  end
end
