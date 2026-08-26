# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Karafka::AiAgent::SyncServiceFactory, type: :service do
  let(:account) { Account.fetch_by_id(1) }
  let(:base_args) do
    {
      event: 'agent_create',
      payload: { 'actor' => { 'type' => 'system' } },
      model_properties: { 'agent_id' => 1, 'name' => 'Bot', 'state' => 'ACTIVE', 'usage_state' => 'ACTIVE' },
      model_changes: nil,
      associations: nil,
      action_epoch: 1_234_567_890.0,
      account_id: account.id
    }
  end

  before do
    account.make_current
  end

  after do
    Account.reset_current
  end

  describe 'EVENT_SERVICE_MAP' do
    it 'maps agent_create to AiAgentUpsertService' do
      expect(described_class::EVENT_SERVICE_MAP['agent_create']).to eq('AiAgentUpsertService')
    end

    it 'maps agent_update to AiAgentUpsertService' do
      expect(described_class::EVENT_SERVICE_MAP['agent_update']).to eq('AiAgentUpsertService')
    end

    it 'maps agent_delete to AiAgentDestroyService' do
      expect(described_class::EVENT_SERVICE_MAP['agent_delete']).to eq('AiAgentDestroyService')
    end

    it 'has exactly 3 entries' do
      expect(described_class::EVENT_SERVICE_MAP.size).to eq(3)
    end
  end

  describe '.build' do
    context 'when event is agent_create' do
      it 'returns an instance of AiAgentUpsertService' do
        result = described_class.build(**base_args.merge(event: 'agent_create'))
        expect(result).to be_a(Karafka::AiAgent::AiAgentUpsertService)
      end
    end

    context 'when event is agent_update' do
      it 'returns an instance of AiAgentUpsertService' do
        result = described_class.build(**base_args.merge(event: 'agent_update'))
        expect(result).to be_a(Karafka::AiAgent::AiAgentUpsertService)
      end
    end

    context 'when event is agent_delete' do
      it 'returns an instance of AiAgentDestroyService' do
        result = described_class.build(**base_args.merge(event: 'agent_delete'))
        expect(result).to be_a(Karafka::AiAgent::AiAgentDestroyService)
      end
    end

    context 'when event is unknown' do
      it 'raises ArgumentError' do
        expect do
          described_class.build(**base_args.merge(event: 'agent_unknown'))
        end.to raise_error(ArgumentError, /Unknown event type: agent_unknown/)
      end

      it 'includes the expected event names in the error message' do
        expect do
          described_class.build(**base_args.merge(event: 'bad_event'))
        end.to raise_error(ArgumentError, /agent_create.*agent_update.*agent_delete/)
      end
    end

    context 'when service class cannot be loaded' do
      before do
        stub_const('Karafka::AiAgent::SyncServiceFactory::EVENT_SERVICE_MAP',
                   described_class::EVENT_SERVICE_MAP.merge('agent_create' => 'NonExistentService'))
      end

      it 'raises NameError' do
        expect do
          described_class.build(**base_args.merge(event: 'agent_create'))
        end.to raise_error(NameError, /NonExistentService could not be loaded/)
      end
    end

    context 'when the built service receives correct arguments' do
      it 'passes all arguments to the service constructor' do
        args = base_args.merge(
          event: 'agent_create',
          model_changes: { 'name' => %w[A B] },
          associations: { 'skills' => [1] }
        )
        result = described_class.build(**args)

        expect(result.event).to eq('agent_create')
        expect(result.model_properties).to eq(args[:model_properties])
        expect(result.model_changes).to eq({ 'name' => %w[A B] })
        expect(result.associations).to eq({ 'skills' => [1] })
        expect(result.action_epoch).to eq(args[:action_epoch])
        expect(result.account_id).to eq(account.id)
      end
    end
  end
end
