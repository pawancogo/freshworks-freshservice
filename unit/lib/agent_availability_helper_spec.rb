# frozen_string_literal: true
require "#{ROOT}/lib/agent_availability_helper"
RSpec.describe AgentAvailabilityHelper, type: :unit do

  let(:account) { instance_double('Account', itsm_agent_availability?: true, features_included?: false) }
  let(:user) { instance_double('User', agent?: true, in_round_robin?: false) }

  before do
    stub_const('Account', class_double('Account').as_stubbed_const)
    allow(Account).to receive(:current).and_return(account)
  end

  describe '.show_availability_toggle?' do
    context 'when agent availability is enabled' do
      it 'returns true if the user is an agent and agent availability is enabled' do
        allow(user).to receive(:agent?).and_return(true)
        allow(account).to receive(:itsm_agent_availability?).and_return(true)

        expect(described_class.show_availability_toggle?(user)).to be true
      end
    end

    context 'when the user is in round robin groups' do
      it 'returns true if the round robin feature is enabled and the user is in round robin groups' do
        allow(account).to receive(:features_included?).with(:round_robin).and_return(true)
        allow(user).to receive(:in_round_robin?).and_return(true)

        expect(described_class.show_availability_toggle?(user)).to be true
      end
    end

    context 'when both agent_availability and round_robin functionality is not present' do
      it 'returns false if the user is not an agent and not in round robin groups' do
        allow(user).to receive(:agent?).and_return(false)
        allow(account).to receive(:itsm_agent_availability?).and_return(false)
        allow(account).to receive(:features_included?).with(:round_robin).and_return(false)

        expect(described_class.show_availability_toggle?(user)).to be false
      end
    end
  end

  describe '.agent_availability_enabled?' do
    let(:user) { instance_double('User', agent?: true) }

    before do
      allow(Account).to receive(:current).and_return(account)
    end

    it 'returns nil if the user is nil' do
      expect(described_class.send(:agent_availability_enabled?, nil)).to be nil
    end

    it 'returns true if the user is an agent and agent availability is enabled' do
      expect(described_class.send(:agent_availability_enabled?, user)).to be true
    end

    it 'returns false if the user is not an agent' do
      allow(user).to receive(:agent?).and_return(false)

      expect(described_class.send(:agent_availability_enabled?, user)).to be false
    end

    it 'returns false if agent availability is not enabled' do
      allow(account).to receive(:itsm_agent_availability?).and_return(false)

      expect(described_class.send(:agent_availability_enabled?, user)).to be false
    end

    it 'returns nil if current_account is not present' do
      allow(user).to receive(:agent?).and_return(true)
      allow(Account).to receive(:current).and_return(nil)

      expect(described_class.send(:agent_availability_enabled?, user)).to be nil
    end
  end

  describe '.user_in_round_robin_groups?' do
    let(:user) { instance_double('User', in_round_robin?: true) }

    before do
      allow(Account).to receive(:current).and_return(account)
    end

    it 'returns true if the round robin feature is enabled and the user is in round robin groups' do
      allow(account).to receive(:features_included?).with(:round_robin).and_return(true)
      allow(user).to receive(:in_round_robin?).and_return(true)
      expect(described_class.send(:user_in_round_robin_groups?, user)).to be true
    end

    it 'returns false if the round robin feature is enabled and the user is in absent' do
      allow(account).to receive(:features_included?).with(:round_robin).and_return(true)
      expect(described_class.send(:user_in_round_robin_groups?, nil)).to be nil
    end

    it 'returns false if the round robin feature is not enabled' do
      allow(account).to receive(:features_included?).with(:round_robin).and_return(false)

      expect(described_class.send(:user_in_round_robin_groups?, user)).to be false
    end

    it 'returns false if the user is not in round robin groups' do
      allow(user).to receive(:in_round_robin?).and_return(false)

      expect(described_class.send(:user_in_round_robin_groups?, user)).to be false
    end

    it 'returns nil if the current_account is not present' do
      allow(Account).to receive(:current).and_return(nil)

      expect(described_class.send(:user_in_round_robin_groups?, user)).to be nil
    end

    it 'returns false if the user is not present' do
      expect(described_class.send(:user_in_round_robin_groups?, nil)).to be false
    end
  end
end
