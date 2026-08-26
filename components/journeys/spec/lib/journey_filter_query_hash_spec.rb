# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Journeys::JourneysFilterQueryHash do
  let(:account) { Account.current }
  let(:user) do
    u = account.all_users.first || create(:user, account: account)
    User.current = u
    u
  end

  before { @agent.make_current }
  describe '#to_json' do
    it 'converts basic query to presentable format' do
      input = [{ condition: 'status', operator: 'is_in', value: ['open'] }]
      result = described_class.new(input).to_json
      expect(result[:query_hash].first['condition']).to eq('status')
      expect(result[:query_hash].first['value']).to eq(['open'])
    end

    it 'adds meta for autocomplete fields like requester_id' do
      input = [{ condition: 'requester_id', operator: 'is', value: [user.id.to_s] }]
      result = described_class.new(input).to_json
      expect(result[:meta]['requester_id']).not_to be_nil
    end

    it 'replaces special ID 0 or -1 with current user ID' do
      input = [{ condition: 'requester_id', operator: 'is', value: ['-1'] }]
      result = described_class.new(input).to_json
      expect(result[:query_hash].first['value']).to include(user.id.to_s)
    end
  end

  describe '#to_system_format' do
    it 'converts query to system format string' do
      input = [{ condition: 'status', operator: 'is_in', value: ['open'] }]
      result = described_class.new(input).to_system_format
      expect(result.first['value']).to eq('open')
    end
  end
end
