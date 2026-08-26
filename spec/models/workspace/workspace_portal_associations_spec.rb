# frozen_string_literal: false

require 'spec_helper'

RSpec.describe Workspace, type: :model do
  include WorkspaceTestHelper

  def create_test_portal(account, name: 'P')
    portal = Portal.new(name: name, account_id: account.id, portal_url: "#{Faker::Internet.domain_name}.com")
    allow(portal).to receive(:create_cert).and_return(true)
    allow(portal).to receive(:enqueue_ssl_status_poller).and_return(true)
    portal.save!
    portal
  end

  describe 'associations' do
    it { is_expected.to have_many(:workspace_shared_settings).class_name('WorkspaceSharedSetting').with_primary_key(:display_id).inverse_of(:workspace) }
    it { is_expected.to have_many(:portal_settings).class_name('WorkspaceSharedSetting').with_primary_key(:display_id).with_foreign_key(:workspace_id).inverse_of(:workspace) }
  end

  describe '#portal_setting' do
    let(:account) { @account.make_current }
    let(:workspace) { create_workspace({}) }
    let(:portal) { account.main_portal_from_cache }
    let(:created_by) { account.users.first&.id || 1 }

    before do
      allow(Account).to receive(:current).and_return(account)
      stub_request(:any, /fs-attachment-test.s3.amazonaws.com/).to_return(status: 200, body: '', headers: {})
    end

    it 'returns the first portal setting when present' do
      WorkspaceSharedSetting.find_or_create_by!(account_id: account.id, workspace_id: workspace.display_id, setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal], setting_id: portal.id) { |s| s.created_by = created_by }
      expect(workspace.portal_setting.setting_id).to eq(portal.id)
    end

    it 'returns nil when no portal settings exist' do
      WorkspaceSharedSetting.where(account_id: account.id, workspace_id: workspace.display_id, setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal]).delete_all
      expect(workspace.portal_setting).to be_nil
    end
  end

  describe '#create_portal_setting' do
    let(:account) { @account.make_current }
    let(:workspace) { create_workspace({}) }
    let(:portal) { account.main_portal_from_cache }
    let(:created_by) { account.users.first&.id || 1 }

    before do
      allow(Account).to receive(:current).and_return(account)
      stub_request(:any, /fs-attachment-test.s3.amazonaws.com/).to_return(status: 200, body: '', headers: {})
      WorkspaceSharedSetting.where(account_id: account.id, workspace_id: workspace.display_id, setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal]).delete_all
    end

    it 'creates and returns a new portal setting' do
      setting = nil

      expect do
        setting = workspace.create_portal_setting(setting_id: portal.id, created_by: created_by)
      end.to change { workspace.portal_settings.count }.by(1)

      expect(setting.setting_id).to eq(portal.id)
      expect(setting.workspace_id).to eq(workspace.display_id)
    end
  end

  describe '#portal_ids_with_global_mapping', account_mode: :itsm do
    let(:account) { @account.make_current }
    let(:workspace) { create_workspace({}) }
    let(:portal1) { account.main_portal_from_cache }
    let(:portal2) { create_test_portal(account, name: 'Portal 2') }
    let(:created_by) { account.users.first&.id || 1 }

    before do
      allow(Account).to receive(:current).and_return(account)
      stub_request(:any, /fs-attachment-test.s3.amazonaws.com/).to_return(status: 200, body: '', headers: {})
      WorkspaceSharedSetting.where(
        account_id: account.id,
        workspace_id: [workspace.display_id, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID],
        setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal]
      ).delete_all
      workspace.instance_variable_set(:@portal_ids_with_global_mapping, nil)
    end

    it 'returns portal IDs from direct mappings' do
      WorkspaceSharedSetting.find_or_create_by!(
        account_id: account.id,
        workspace_id: workspace.display_id,
        setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal],
        setting_id: portal1.id
      ) { |setting| setting.created_by = created_by }

      expect(workspace.portal_ids_with_global_mapping).to include(portal1.id)
    end

    it 'returns portal IDs from global mappings' do
      WorkspaceSharedSetting.find_or_create_by!(
        account_id: account.id,
        workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
        setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal],
        setting_id: portal1.id
      ) { |setting| setting.created_by = created_by }

      expect(workspace.portal_ids_with_global_mapping).to include(portal1.id)
    end

    it 'returns portal IDs from both direct and global mappings' do
      WorkspaceSharedSetting.find_or_create_by!(
        account_id: account.id,
        workspace_id: workspace.display_id,
        setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal],
        setting_id: portal1.id
      ) { |setting| setting.created_by = created_by }
      WorkspaceSharedSetting.find_or_create_by!(
        account_id: account.id,
        workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
        setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal],
        setting_id: portal2.id
      ) { |setting| setting.created_by = created_by }

      portal_ids = workspace.portal_ids_with_global_mapping
      expect(portal_ids).to contain_exactly(portal1.id, portal2.id)
      expect(portal_ids.uniq).to eq(portal_ids)
    end

    it 'returns empty array when no portal mappings exist' do
      expect(workspace.portal_ids_with_global_mapping).to eq([])
    end

    it 'memoizes the result' do
      WorkspaceSharedSetting.find_or_create_by!(
        account_id: account.id,
        workspace_id: workspace.display_id,
        setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal],
        setting_id: portal1.id
      ) { |setting| setting.created_by = created_by }

      expect(::WorkspaceSharedSetting).to receive(:where).once.and_call_original
      first_result = workspace.portal_ids_with_global_mapping
      second_result = workspace.portal_ids_with_global_mapping

      expect(first_result).to eq(second_result)
    end

    it 're-queries when memoization is cleared' do
      WorkspaceSharedSetting.find_or_create_by!(
        account_id: account.id,
        workspace_id: workspace.display_id,
        setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal],
        setting_id: portal1.id
      ) { |setting| setting.created_by = created_by }

      workspace.portal_ids_with_global_mapping
      workspace.instance_variable_set(:@portal_ids_with_global_mapping, nil)

      expect(::WorkspaceSharedSetting).to receive(:where).and_call_original
      workspace.portal_ids_with_global_mapping
    end
  end

  describe 'after_create :create_or_update_workspace_at_fid if condition (workspace.rb line 90)' do
    let(:create_or_update_workspace_at_fid_if_proc) do
      callback = Workspace._create_callbacks.find { |c| c.filter == :create_or_update_workspace_at_fid }
      expect(callback).to be_present
      raw_if = callback.instance_variable_get(:@if)
      expect(raw_if).to be_present
      condition = raw_if.is_a?(Proc) ? raw_if : raw_if.grep(Proc).last
      expect(condition).to be_a(Proc)
      condition
    end

    let(:workspace) do
      Workspace.new(
        account_id: @account.id,
        name: "FID sync condition #{SecureRandom.hex(4)}",
        template_type: Workspace::TEMPLATE_TYPE[:it],
        state: Workspace::WORKSPACE_STATE[:active],
        display_id: FactoryBot.generate(:workspace_helper_display_id)
      )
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

    def expect_fid_sync_after_create_condition(expected)
      expect(workspace.instance_exec(&create_or_update_workspace_at_fid_if_proc)).to eq(expected)
    end

    it 'raises NoMethodError when Account.current is nil (aloha_signup? requires current account)' do
      allow(Account).to receive(:current).and_return(nil)
      allow(workspace).to receive(:sync_ws_fid?).and_return(true)
      expect { workspace.instance_exec(&create_or_update_workspace_at_fid_if_proc) }
        .to raise_error(NoMethodError, /aloha_signup\?/)
    end

    context 'when RequestStore.store[:aloha_signup] is true' do
      before { RequestStore.store[:aloha_signup] = true }

      context 'when Account.current is present' do
        before { allow(Account).to receive(:current).and_return(@account) }

        context 'when sync_ws_fid? is true' do
          before { allow(workspace).to receive(:sync_ws_fid?).and_return(true) }

          it { expect_fid_sync_after_create_condition(false) }
        end

        context 'when sync_ws_fid? is false' do
          before { allow(workspace).to receive(:sync_ws_fid?).and_return(false) }

          it { expect_fid_sync_after_create_condition(false) }
        end

        context 'when sync_ws_fid? is nil' do
          before { allow(workspace).to receive(:sync_ws_fid?).and_return(nil) }

          it { expect_fid_sync_after_create_condition(false) }
        end
      end
    end

    context 'when RequestStore.store[:aloha_signup] is false' do
      before { RequestStore.store[:aloha_signup] = false }

      context 'when Account.current is present' do
        before { allow(Account).to receive(:current).and_return(@account) }

        context 'when sync_ws_fid? is true' do
          before { allow(workspace).to receive(:sync_ws_fid?).and_return(true) }

          it { expect_fid_sync_after_create_condition(true) }
        end

        context 'when sync_ws_fid? is false' do
          before { allow(workspace).to receive(:sync_ws_fid?).and_return(false) }

          it { expect_fid_sync_after_create_condition(false) }
        end

        context 'when sync_ws_fid? is nil' do
          before { allow(workspace).to receive(:sync_ws_fid?).and_return(nil) }

          it { expect_fid_sync_after_create_condition(nil) }
        end
      end
    end

    context 'when RequestStore.store[:aloha_signup] is nil (key absent)' do
      before { RequestStore.store.delete(:aloha_signup) }

      context 'when Account.current is present' do
        before { allow(Account).to receive(:current).and_return(@account) }

        context 'when sync_ws_fid? is true' do
          before { allow(workspace).to receive(:sync_ws_fid?).and_return(true) }

          it { expect_fid_sync_after_create_condition(true) }
        end

        context 'when sync_ws_fid? is false' do
          before { allow(workspace).to receive(:sync_ws_fid?).and_return(false) }

          it { expect_fid_sync_after_create_condition(false) }
        end

        context 'when sync_ws_fid? is nil' do
          before { allow(workspace).to receive(:sync_ws_fid?).and_return(nil) }

          it { expect_fid_sync_after_create_condition(nil) }
        end
      end
    end
  end
end
