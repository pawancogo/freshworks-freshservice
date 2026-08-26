# frozen_string_literal: true

require 'rails_helper'

RSpec.describe WorkspaceStrategy, type: :model do
  subject(:validation) { described_class.new }

  describe 'associations' do
    it { is_expected.to belong_to(:account) }
    it { is_expected.to belong_to(:workspace) }
  end

  it {
    expect(validation).to define_enum_for(:strategy_type)
      .with_values(workspace: 1, client: 2)
  }

  describe 'handle_record_not_unique' do
    let(:workspace) { @account.workspaces.first.make_current }

    it 'raises an error if the record is not unique' do
      FactoryBot.create(:workspace_strategy, account: @account, workspace: workspace)

      expect do
        FactoryBot.create(:workspace_strategy, account: @account, workspace: workspace)
      end.to raise_error(ActiveRecord::RecordNotUnique)
    end
  end

  describe '#deep_merge_metadata' do
    let(:workspace) { @account.workspaces.first.make_current }
    existing_data = { key1: 'value1', key2: { subkey1: 'subvalue1' } }
    let(:workspace_strategy) { FactoryBot.create(:workspace_strategy, account: @account, workspace: workspace, meta_data: existing_data) }

    it 'recursively merges nested hashes' do
      existing_data = { key1: 'value1', key2: { subkey1: 'subvalue1' } }
      new_data = { key2: { subkey2: 'subvalue2' }, key3: 'value3' }
      result = workspace_strategy.send(:deep_merge_metadata, existing_data, new_data)
      expect(result).to eq(true)
    end

    it 'recursively merges nested hashes' do
      existing_data = { key1: 'value1', key2: { subkey1: 'subvalue1' } }
      new_data = { key2: nil }
      result = workspace_strategy.send(:deep_merge_metadata, existing_data, new_data)
      expect(result).to eq(false)
    end
  end

end
