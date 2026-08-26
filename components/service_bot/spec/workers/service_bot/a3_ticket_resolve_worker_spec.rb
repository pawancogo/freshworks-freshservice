# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::A3TicketResolveWorker, type: :worker do
  let(:account) { instance_double('Account', id: 123) }

  let(:worker) { described_class.new }
  let(:a3_ticket_id) { 'a3-thread-123' }
  let(:account_id) { account.id }

  let(:valid_args) do
    {
      'a3_ticket_id' => a3_ticket_id,
      'status' => 'RESOLVED',
      'account_id' => account_id
    }
  end

  let(:mock_response) do
    double('Response', status: 200, body: '{"success": true}')
  end

  before do
    allow(Account).to receive(:current).and_return(account)
  end

  describe '#perform' do
    it 'symbolizes args and sets current user before resolving' do
      expect(worker).to receive(:set_current_user).with(
        hash_including(a3_ticket_id: a3_ticket_id, status: 'RESOLVED', account_id: account_id)
      )
      expect(worker).to receive(:resolve_a3_ticket)

      worker.perform(valid_args)
    end

    context 'with valid RESOLVED status' do
      it 'calls A3 ticket resolve service' do
        resolve_service = instance_double(IntegrationServices::Services::A3::Portal::TicketResolve)
        expect(IntegrationServices::Services::A3::Portal::TicketResolve)
          .to receive(:new)
          .with(a3_ticket_id: a3_ticket_id, status: 'RESOLVED')
          .and_return(resolve_service)
        expect(resolve_service).to receive(:call).and_return(mock_response)

        worker.perform(valid_args)
      end
    end

    context 'with valid HANDOFF status' do
      let(:handoff_args) { valid_args.merge('status' => 'HANDOFF') }

      it 'calls A3 ticket resolve service with HANDOFF status' do
        resolve_service = instance_double(IntegrationServices::Services::A3::Portal::TicketResolve)
        expect(IntegrationServices::Services::A3::Portal::TicketResolve)
          .to receive(:new)
          .with(a3_ticket_id: a3_ticket_id, status: 'HANDOFF')
          .and_return(resolve_service)
        expect(resolve_service).to receive(:call).and_return(mock_response)

        worker.perform(handoff_args)
      end
    end

    context 'when A3 service raises an error' do
      it 'raises the error for retry' do
        resolve_service = instance_double(IntegrationServices::Services::A3::Portal::TicketResolve)
        allow(IntegrationServices::Services::A3::Portal::TicketResolve)
          .to receive(:new)
          .and_return(resolve_service)
        allow(resolve_service).to receive(:call).and_raise(StandardError.new('Network error'))
        expect(Rails.logger).to receive(:error).with(/A3TicketResolveWorker failed/)

        expect { worker.perform(valid_args) }.to raise_error(StandardError, 'Network error')
      end
    end
  end

  describe '#resolve_a3_ticket' do
    it 'logs processing and invokes ticket resolve service' do
      resolve_service = instance_double(IntegrationServices::Services::A3::Portal::TicketResolve, call: mock_response)
      worker.instance_variable_set(:@a3_ticket_id, a3_ticket_id)
      worker.instance_variable_set(:@status, 'RESOLVED')

      expect(Rails.logger).to receive(:info).with(/A3TicketResolveWorker processing/)
      expect(IntegrationServices::Services::A3::Portal::TicketResolve)
        .to receive(:new)
        .with(a3_ticket_id: a3_ticket_id, status: 'RESOLVED')
        .and_return(resolve_service)

      worker.send(:resolve_a3_ticket)
    end
  end

  describe 'sidekiq_options' do
    it 'uses the correct queue' do
      expect(described_class.sidekiq_options['queue']).to eq(:ai_agent_studio_ticket_resolve)
    end

    it 'has retry set to 3' do
      expect(described_class.sidekiq_options['retry']).to eq(3)
    end
  end
end
