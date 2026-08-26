# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itil::MultiplePortalsHelper, type: :helper do
  include Itil::MultiplePortalsHelper

  let(:account) { @account }
  let(:user1) { add_test_agent(account) }
  let(:user2) { add_test_agent(account) }

  before do
    allow(helper).to receive(:current_account).and_return(account)
  end

  context 'when portal_config is blank' do
    it 'returns []' do
      mock_portal = double('Portal', va_testing_config: nil)
      allow(helper).to receive(:current_portal).and_return(mock_portal)

      expect(helper.va_portal_active_users).to eq([])
    end
  end

  context 'when testing_group users are present' do
    it 'returns mapped user hashes (id, name, email)' do
      users = [user1, user2]
      testing_config = {
        testing_group: {
          users: users.map(&:id)
        }
      }

      mock_portal = double('Portal', va_testing_config: testing_config)
      allow(helper).to receive(:current_portal).and_return(mock_portal)

      expect(account.users).to receive(:where).with(id: users.map(&:id)).and_call_original

      result = helper.va_portal_active_users
      expect(result).to match_array(
        users.map { |u| { id: u.id, name: u.name, email: u.email } }
      )
    end
  end

  context 'when testing_group key exists but users list is empty' do
    it 'returns []' do
      testing_config = { testing_group: { users: [] } }
      mock_portal = double('Portal', va_testing_config: testing_config)
      allow(helper).to receive(:current_portal).and_return(mock_portal)

      expect(helper.va_portal_active_users).to eq([])
    end
  end
end
