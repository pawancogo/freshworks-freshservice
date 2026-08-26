# frozen_string_literal: true
require "#{ROOT}/lib/service_objects/agent/round_robin_cache_updater"

RSpec.describe ServiceObjects::Agent::RoundRobinCacheUpdater, type: :unit do
  let(:account) { double('Account', id: 1) }
  let(:agent) { double('Agent', id: 1, user_id: 1, available?: true) }
  let(:group) { double('Group', id: 1, ticket_assign_type: 1) }
  let(:agent_group) { double('AgentGroup', group: group) }
  let(:agent_groups_relation) { double('AgentGroupsRelation') }
  let(:includes_relation) { double('IncludesRelation') }

  subject(:updater) do
    described_class.new(agent: agent, account: account)
  end

  before do
    stub_const("Group::TICKET_ASSIGN_TYPE", { round_robin: 1 })
    stub_const('Account', class_double('Account').as_stubbed_const)
    stub_const('TaggedLogWriter', class_double('TaggedLogWriter').as_stubbed_const)
  end

  describe '#initialize' do
    it 'sets the agent and account attributes' do
      expect(updater.agent).to eq(agent)
      expect(updater.account).to eq(account)
    end

    it 'defaults account to Account.current if not provided' do
      allow(Account).to receive(:current).and_return(account)
      updater = described_class.new(agent: agent)
      expect(updater.account).to eq(account)
    end
  end

  describe 'BATCH_SIZE' do
    it 'is set to 100' do
      expect(described_class::BATCH_SIZE).to eq(100)
    end
  end

  describe '#call' do
    context 'when round robin feature is disabled' do
      before do
        allow(account).to receive(:features_included?).with(:round_robin).and_return(false)
      end

      it 'returns without processing' do
        expect(agent).not_to receive(:agent_groups)
        updater.call
      end
    end

    context 'when round robin feature is enabled' do
      before do
        allow(account).to receive(:features_included?).with(:round_robin).and_return(true)
        allow(agent).to receive(:agent_groups).and_return(agent_groups_relation)
        allow(agent_groups_relation).to receive(:where).with(observer: false).and_return(includes_relation)
        allow(includes_relation).to receive(:includes).with(:group).and_return(includes_relation)
      end

      context 'when agent is available' do
        before do
          allow(agent).to receive(:available?).and_return(true)
        end

        it 'adds agent to round robin group' do
          allow(includes_relation).to receive(:find_in_batches)
            .with(batch_size: described_class::BATCH_SIZE)
            .and_yield([agent_group])

          expect(group).to receive(:add_or_remove_agent).with(1, true)
          updater.call
        end
      end

      context 'when agent is unavailable' do
        before do
          allow(agent).to receive(:available?).and_return(false)
        end

        it 'removes agent from round robin group' do
          allow(includes_relation).to receive(:find_in_batches)
            .with(batch_size: described_class::BATCH_SIZE)
            .and_yield([agent_group])

          expect(group).to receive(:add_or_remove_agent).with(1, false)
          updater.call
        end
      end

      context 'when group is not a round robin group' do
        before do
          allow(group).to receive(:ticket_assign_type).and_return(0)
        end

        it 'does not update the group cache' do
          allow(includes_relation).to receive(:find_in_batches)
            .with(batch_size: described_class::BATCH_SIZE)
            .and_yield([agent_group])

          expect(group).not_to receive(:add_or_remove_agent)
          updater.call
        end
      end

      context 'when redis operation fails' do
        before do
          allow(agent).to receive(:available?).and_return(true)
          allow(group).to receive(:add_or_remove_agent).and_raise(StandardError.new('Redis error'))
          allow(TaggedLogWriter).to receive(:error)
        end

        it 'logs the error and continues processing' do
          allow(includes_relation).to receive(:find_in_batches)
            .with(batch_size: described_class::BATCH_SIZE)
            .and_yield([agent_group])

          expect { updater.call }.not_to raise_error
          expect(TaggedLogWriter).to have_received(:error).with(
            hash_including(
              msg: start_with('Error while updating round robin cache for agent 1'),
              tag: 'AgentRoundRobinCacheUpdate - 1'
            )
          )
        end
      end

      context 'when processing multiple groups' do
        let(:group2) { double('Group', id: 2, ticket_assign_type: 1) }
        let(:agent_group2) { double('AgentGroup', group: group2) }
        let(:non_rr_group) { double('Group', id: 3, ticket_assign_type: 0) }
        let(:agent_group3) { double('AgentGroup', group: non_rr_group) }

        before do
          allow(agent).to receive(:available?).and_return(true)
          allow(includes_relation).to receive(:find_in_batches)
            .with(batch_size: described_class::BATCH_SIZE)
            .and_yield([agent_group, agent_group2, agent_group3])
        end

        it 'processes only round robin groups' do
          expect(group).to receive(:add_or_remove_agent).with(1, true)
          expect(group2).to receive(:add_or_remove_agent).with(1, true)
          expect(non_rr_group).not_to receive(:add_or_remove_agent)
          updater.call
        end
      end
    end
  end

  describe '#round_robin_feature_enabled?' do
    it 'checks if round robin feature is enabled' do
      expect(account).to receive(:features_included?).with(:round_robin).and_return(true)
      expect(updater.send(:round_robin_feature_enabled?)).to be true
    end
  end

  describe '#round_robin_group?' do
    it 'returns true when it is round robin group' do
      expect(updater.send(:round_robin_group?, group)).to be true
    end

    it 'returns false when it is non-round robin group' do
      allow(group).to receive(:ticket_assign_type).and_return(0)
      expect(updater.send(:round_robin_group?, group)).to be false
    end
  end

  describe '#add_agent?' do
    it 'returns true when agent is available' do
      allow(agent).to receive(:available?).and_return(true)
      expect(updater.send(:add_agent?)).to be true
    end

    it 'returns false when agent is unavailable' do
      allow(agent).to receive(:available?).and_return(false)
      expect(updater.send(:add_agent?)).to be false
    end
  end
end
