# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Seeds::Account::Msp::Groups, type: :model do
  let(:system_user) { @account.system_user_from_cache }
  let(:global_workspace) { @account.global_workspace_from_cache }
  let(:default_groups) do
    {
      msp: {
        it: [
          ['Support', 'Handles IT-related issues'],
          ['Operations', 'Manages IT infrastructure']
        ]
      }
    }
  end
  let(:business_function) { 'it' }

  before do
    @account.workspaces.first.make_current
    stub_const('GroupConstants::TEMPLATE_DEFAULT_AGENT_GROUPS_WITH_DESCRIPTION', default_groups)
    stub_const('Group::BUSINESS_FUNCTION_SIGNUP_MAPPING', { it: business_function })
  end

  describe '.call' do
    it 'calls the seed method' do
      expect_any_instance_of(described_class).to receive(:seed).once
      described_class.call
    end

    it 'does not seed if workspace is cloned' do
      allow_any_instance_of(Account).to receive(:cloned_account?).and_return(true)
      expect_any_instance_of(described_class).not_to receive(:seed_account_data_groups)
      described_class.call
    end
  end

  describe '#seed' do
    it 'sets the current user and seeds account data groups' do
      expect_any_instance_of(described_class).to receive(:set_current_user)
      expect_any_instance_of(described_class).to receive(:seed_account_data_groups)
      described_class.new.send(:seed)
    end
  end

  describe '#seed_account_data_groups' do
    it 'seeds account data groups based on the MSP IT template' do
      expected_group_data = [
        {
          account_id: @account.id,
          name: 'Support',
          description: 'Handles IT-related issues',
          workspace_id: global_workspace.display_id,
          business_function: business_function
        },
        {
          account_id: @account.id,
          name: 'Operations',
          description: 'Manages IT infrastructure',
          workspace_id: global_workspace.display_id,
          business_function: business_function
        }
      ]

      expect(Group).to receive(:seed_many).with(:account_id, :name, expected_group_data)
      described_class.new.send(:seed_account_data_groups)
    end
  end

  describe '#current_account' do
    it 'returns the current account' do
      expect(described_class.new.send(:current_account)).to eq(@account)
    end
  end

  describe '#set_current_user' do
    it 'sets the current user to the system user from cache' do
      expect_any_instance_of(User).to receive(:make_current).once
      described_class.new.send(:set_current_user)
    end
  end
end
