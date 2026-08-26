# frozen_string_literal: true

require 'rails_helper'
require Sla::Engine.root.join('spec/support/sla_policy_helper.rb')

RSpec.describe WorkspaceSharedSetting, type: :model do
  include SlaPolicyHelper
  include WorkspaceTestHelper

  let(:test_workspace) { create_workspace(state: Workspace::WORKSPACE_STATE[:active], primary: false) }
  let(:another_workspace) { create_workspace(state: Workspace::WORKSPACE_STATE[:active], primary: false) }

  describe 'associations' do
    it { is_expected.to belong_to(:account) }
    it { is_expected.to belong_to(:workspace) }
    it { is_expected.to belong_to(:setting) }
  end

  describe 'table and primary key' do
    it 'has the correct table name' do
      expect(described_class.table_name).to eq('workspace_shared_settings')
    end

    it 'has the correct primary key' do
      expect(described_class.primary_key).to eq('id')
    end
  end

  describe 'handle_record_not_unique' do
    let(:workspace) { @account.workspaces.first.make_current }
    let(:setting_id) { Faker::Number.number(digits: 2) }

    it 'raises an error if the record is not unique' do
      FactoryBot.create(:workspace_shared_setting, account: @account, workspace: workspace, setting_id: setting_id)

      expect do
        FactoryBot.create(:workspace_shared_setting, account: @account, workspace: workspace, setting_id: setting_id)
      end.to raise_error(ActiveRecord::RecordNotUnique)
    end
  end

  describe '#setting_type' do
    let(:shared_setting) { described_class.new(setting_type_id: 1) }

    it 'returns the associated model class for the setting_type_id' do
      expect(shared_setting.setting_type).to eq(Helpdesk::SlaPolicy)
    end

    it 'returns nil if the setting_type_id does not exist in SETTING_TYPE_MAP' do
      shared_setting.setting_type_id = 999
      expect(shared_setting.setting_type).to be_nil
    end
  end

  describe '#setting' do
    let(:sla_policy) { create_sla_policy({ workspace_id: test_workspace.display_id}) }
    let(:shared_setting) { FactoryBot.create(:workspace_shared_setting, account: @account, workspace: test_workspace, setting_id: sla_policy.id) }

    context 'when the associated record exists' do
      it 'returns the associated object' do
        expect(shared_setting.setting).to eq(sla_policy)
      end
    end

    context 'when setting_type_id is invalid' do
      before { shared_setting.setting_type_id = 999 }

      it 'returns nil' do
        expect(shared_setting.setting).to be_nil
      end
    end
  end
end
