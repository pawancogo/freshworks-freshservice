# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Gchat::InstallationConfigs, type: :unit do
  before do
    @agent.make_current
  end

  let(:account) { Account.current }
  let(:user) { User.current }
  let(:expected_key) { "SERVICEBOT_STATES:gchat:#{account.id}:#{user.id}" }

  describe '.states_key' do
    it 'returns the redis key interpolated with gchat, account id and user id' do
      expect(described_class.states_key).to eq(expected_key)
    end
  end

  describe '.states' do
    context 'when redis has stored states' do
      let(:stored_data) { { 'virtual_agent' => true, 'upgrade_available' => false }.to_json }

      before do
        allow(BaseRedis).to receive(:get_key).with(expected_key).and_return(stored_data)
      end

      it 'returns parsed JSON with indifferent access' do
        result = described_class.states
        expect(result[:virtual_agent]).to be true
        expect(result['virtual_agent']).to be true
        expect(result[:upgrade_available]).to be false
      end
    end

    context 'when redis key does not exist' do
      before do
        allow(BaseRedis).to receive(:get_key).with(expected_key).and_return(nil)
      end

      it 'returns an empty hash with indifferent access' do
        result = described_class.states
        expect(result).to eq({})
        expect(result).to be_a(ActiveSupport::HashWithIndifferentAccess)
      end
    end
  end

  describe '.expire!' do
    it 'removes the states key from redis' do
      expect(BaseRedis).to receive(:remove_key).with(expected_key)
      described_class.expire!
    end
  end
end
