# frozen_string_literal: true

require 'spec_helper'

RSpec.describe User, type: :model do
  before do
    @account.make_current
  end

  describe '#helpdesk_agent_updated?' do
    it 'returns true when helpdesk_agent was changed' do
      user = @account.technicians.first
      user.instance_variable_set(:@all_changes, { helpdesk_agent: [false, true] })
      expect(user.helpdesk_agent_updated?).to be true
    end

    it 'returns false when helpdesk_agent was not changed' do
      user = @account.technicians.first
      user.instance_variable_set(:@all_changes, { name: %w[Old New] })
      expect(user.helpdesk_agent_updated?).to be false
    end

    it 'returns false when @all_changes is empty' do
      user = @account.technicians.first
      user.instance_variable_set(:@all_changes, {})
      expect(user.helpdesk_agent_updated?).to be false
    end
  end

  describe '#show_ai_agents?' do
    let(:user) { @account.users.first }

    it 'returns true when user is account admin and chat_ai_agent_studio is enabled' do
      allow(user).to receive(:is_account_admin?).and_return(true)
      allow(Account.current).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
      expect(user.show_ai_agents?).to be true
    end

    it 'returns false when user is not account admin' do
      allow(user).to receive(:is_account_admin?).and_return(false)
      allow(Account.current).to receive(:chat_ai_agent_studio_enabled?).and_return(true)
      expect(user.show_ai_agents?).to be false
    end

    it 'returns false when chat_ai_agent_studio is not enabled' do
      allow(user).to receive(:is_account_admin?).and_return(true)
      allow(Account.current).to receive(:chat_ai_agent_studio_enabled?).and_return(false)
      expect(user.show_ai_agents?).to be false
    end
  end
end
