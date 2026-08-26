# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Karafka::AiAgent::SyncService, type: :service do
  let(:account) { Account.fetch_by_id(1) }
  let(:event) { 'agent_create' }
  let(:payload) { { 'model_properties' => { 'agent_id' => 1, 'name' => 'Bot', 'agent_type' => 'CHAT' } } }
  let(:model_properties) { payload['model_properties'] }
  let(:model_changes) { nil }
  let(:associations) { nil }
  let(:action_epoch) { 1_767_671_317.610291 }
  let(:account_id) { account.id }

  let(:service) do
    described_class.new(
      event: event,
      payload: payload,
      model_properties: model_properties,
      model_changes: model_changes,
      associations: associations,
      action_epoch: action_epoch,
      account_id: account_id
    )
  end

  before do
    account.make_current
  end

  after do
    Account.reset_current
  end

  describe 'attributes' do
    it 'exposes event' do
      expect(service.event).to eq(event)
    end

    it 'exposes payload' do
      expect(service.payload).to eq(payload)
    end

    it 'exposes model_properties' do
      expect(service.model_properties).to eq(model_properties)
    end

    it 'exposes model_changes' do
      expect(service.model_changes).to be_nil
    end

    it 'exposes associations' do
      expect(service.associations).to be_nil
    end

    it 'exposes action_epoch' do
      expect(service.action_epoch).to eq(action_epoch)
    end

    it 'exposes account_id' do
      expect(service.account_id).to eq(account_id)
    end
  end

  describe '#call' do
    let(:factory_service_double) { instance_double(Karafka::AiAgent::AiAgentUpsertService) }

    before do
      allow(Karafka::AiAgent::SyncServiceFactory).to receive(:build).and_return(factory_service_double)
      allow(factory_service_double).to receive(:call).and_return(:result)
    end

    it 'delegates to SyncServiceFactory.build' do
      expect(Karafka::AiAgent::SyncServiceFactory).to receive(:build).with(
        event: event,
        payload: payload,
        model_properties: model_properties,
        model_changes: model_changes,
        associations: associations,
        action_epoch: action_epoch,
        account_id: account_id
      )
      service.call
    end

    it 'calls the service returned by the factory' do
      expect(factory_service_double).to receive(:call)
      service.call
    end

    it 'returns the result from the factory service' do
      expect(service.call).to eq(:result)
    end

    context 'when model_changes and associations are provided' do
      let(:model_changes) { { 'name' => %w[Old New] } }
      let(:associations) { { 'skills' => [1, 2] } }

      it 'passes them to SyncServiceFactory.build' do
        expect(Karafka::AiAgent::SyncServiceFactory).to receive(:build).with(
          event: event,
          payload: payload,
          model_properties: model_properties,
          model_changes: model_changes,
          associations: associations,
          action_epoch: action_epoch,
          account_id: account_id
        )
        service.call
      end
    end

    context 'when factory service raises an error' do
      before do
        allow(factory_service_double).to receive(:call).and_raise(StandardError, 'boom')
      end

      it 're-raises the error' do
        expect { service.call }.to raise_error(StandardError, 'boom')
      end

      it 'logs the error message' do
        expect(Rails.logger).to receive(:error).with(/Error processing event #{event}: boom/)
        expect(Rails.logger).to receive(:error).with(/Backtrace:/)
        expect { service.call }.to raise_error(StandardError)
      end
    end
  end

  describe '.call (class method via ApplicationService)' do
    let(:factory_service_double) { instance_double(Karafka::AiAgent::AiAgentUpsertService) }

    before do
      allow(Karafka::AiAgent::SyncServiceFactory).to receive(:build).and_return(factory_service_double)
      allow(factory_service_double).to receive(:call).and_return(:result)
    end

    it 'instantiates and calls the service' do
      result = described_class.call(
        event: event,
        payload: payload,
        model_properties: model_properties,
        model_changes: model_changes,
        associations: associations,
        action_epoch: action_epoch,
        account_id: account_id
      )
      expect(result).to eq(:result)
    end
  end
end
