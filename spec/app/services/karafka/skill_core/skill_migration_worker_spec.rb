# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Karafka::SkillCore::SkillMigrationWorker, type: :worker do
  let(:worker) { described_class.new }
  let(:ticket_id) { 123 }
  let(:skill_id) { 456 }
  let(:job_args) do
    {
      'ticket_id' => ticket_id,
      'skill_id' => skill_id
    }
  end
  let(:account) { instance_double(Account, id: 789) }
  let(:ticket) { instance_double(Helpdesk::Ticket, id: ticket_id) }
  let(:central_service) { instance_double(FreshpipeServices::PushToCentral) }
  let(:event_uuid) { 'test-uuid-123' }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(account).to receive(:tickets).and_return(double(find_by: ticket))
    allow(Rails.logger).to receive(:error)
    allow(UUIDTools::UUID).to receive(:timestamp_create).and_return(double(hexdigest: event_uuid))
    allow(FreshpipeServices::PushToCentral).to receive(:new).and_return(central_service)
    allow(central_service).to receive(:build_payload)
    allow(central_service).to receive(:make_request)
    allow(FsLogger).to receive(:central)
  end

  describe '#perform' do
    context 'when job executes successfully' do
      let(:model_properties) { { test: 'data' } }

      before do
        allow(ticket).to receive(:collect_properties_v2).and_return(model_properties)
        allow(worker).to receive(:push_migrated_ticket_to_central)
      end

      it 'symbolizes the job arguments' do
        expect(job_args).to receive(:deep_symbolize_keys!)
        worker.perform(job_args)
      end

      it 'finds the ticket by ID' do
        worker.perform(job_args)
        expect(account.tickets).to have_received(:find_by).with(id: ticket_id)
      end

      it 'calls push_migrated_ticket_to_central with correct arguments' do
        worker.perform(job_args)
        expect(worker).to have_received(:push_migrated_ticket_to_central).with(ticket, skill_id)
      end

      it 'does not log any errors when successful' do
        worker.perform(job_args)
        expect(Rails.logger).not_to have_received(:error)
      end
    end

    context 'when ticket is not found' do
      before do
        allow(account.tickets).to receive(:find_by).and_return(nil)
        allow(worker).to receive(:push_migrated_ticket_to_central)
      end

      it 'calls push_migrated_ticket_to_central with nil ticket' do
        worker.perform(job_args)
        expect(worker).to have_received(:push_migrated_ticket_to_central).with(nil, skill_id)
      end
    end

    context 'when an exception occurs during execution' do
      let(:error_message) { 'Database connection failed' }
      let(:exception) { StandardError.new(error_message) }

      before do
        allow(worker).to receive(:push_migrated_ticket_to_central).and_raise(exception)
      end

      it 'logs the error with detailed information' do
        expected_log_message = "Exception in SkillMigrationWorker for ticket: #{ticket_id}, account_id: #{account.id}, message: #{error_message}"

        expect { worker.perform(job_args) }.to raise_error(exception)
        expect(Rails.logger).to have_received(:error).with(expected_log_message)
      end

      it 're-raises the exception' do
        expect { worker.perform(job_args) }.to raise_error(exception)
      end
    end

    context 'when job_args is empty' do
      let(:empty_args) { {} }

      before do
        allow(empty_args).to receive(:deep_symbolize_keys!)
        allow(account.tickets).to receive(:find_by).with(id: nil).and_return(nil)
        allow(worker).to receive(:push_migrated_ticket_to_central)
      end

      it 'handles empty arguments gracefully' do
        worker.perform(empty_args)
        expect(account.tickets).to have_received(:find_by).with(id: nil)
        expect(worker).to have_received(:push_migrated_ticket_to_central).with(nil, nil)
      end
    end

    context 'when job_args has string keys' do
      before do
        allow(worker).to receive(:push_migrated_ticket_to_central)
      end

      it 'properly converts string keys to symbols' do
        original_args = job_args.dup
        worker.perform(job_args)
        # The method should have been called with symbolized keys
        expect(worker).to have_received(:push_migrated_ticket_to_central).with(ticket, skill_id)
        # Original args should be modified (deep_symbolize_keys! is destructive)
        expect(job_args).not_to eq(original_args)
      end
    end
  end

  describe '#push_migrated_ticket_to_central' do
    let(:central_options) { { payload_type: 'ticket_sync' } }
    let(:model_properties) do
      {
        central_changes: { model_changes: {} },
        event_uuid: nil
      }
    end
    let(:model_changes) do
      {
        skill_id: [
          Enrichment::Constant::DONT_CARE_VALUE,
          skill_id
        ]
      }
    end

    before do
      allow(ticket).to receive(:collect_properties_v2).and_return(model_properties)
      allow(worker).to receive(:collect_model_changes).and_return(model_changes)
      allow(worker).to receive(:push_to_central)
    end

    context 'when push is successful' do
      it 'calls collect_properties_v2 with correct options' do
        worker.send(:push_migrated_ticket_to_central, ticket, skill_id)
        expect(ticket).to have_received(:collect_properties_v2).with(central_options)
      end

      it 'collects model changes for skill_id' do
        worker.send(:push_migrated_ticket_to_central, ticket, skill_id)
        expect(worker).to have_received(:collect_model_changes).with(skill_id)
      end

      it 'sets central_changes model_changes correctly' do
        worker.send(:push_migrated_ticket_to_central, ticket, skill_id)
        expect(model_properties[:central_changes][:model_changes]).to eq(model_changes)
      end

      it 'generates and sets event_uuid' do
        worker.send(:push_migrated_ticket_to_central, ticket, skill_id)
        expect(UUIDTools::UUID).to have_received(:timestamp_create)
        expect(model_properties[:event_uuid]).to eq(event_uuid)
      end

      it 'calls push_to_central with model_properties' do
        worker.send(:push_migrated_ticket_to_central, ticket, skill_id)
        expect(worker).to have_received(:push_to_central).with(model_properties)
      end

      it 'does not log any errors' do
        worker.send(:push_migrated_ticket_to_central, ticket, skill_id)
        expect(Rails.logger).not_to have_received(:error)
      end
    end

    context 'when an exception occurs during payload creation' do
      let(:error_message) { 'Failed to collect properties' }
      let(:exception) { StandardError.new(error_message) }

      before do
        allow(ticket).to receive(:collect_properties_v2).and_raise(exception)
      end

      it 'logs the error with detailed information' do
        expect { worker.send(:push_migrated_ticket_to_central, ticket, skill_id) }.to raise_error(exception)
        expect(Rails.logger).to have_received(:error) do |message|
          expect(message).to include("Error occurred while pushing payload for skill migration - ticket #{ticket.id}, account - #{account.id}")
          expect(message).to include("error #{exception.inspect}")
          expect(message).to include('backtrace')
        end
      end

      it 're-raises the exception' do
        expect { worker.send(:push_migrated_ticket_to_central, ticket, skill_id) }.to raise_error(exception)
      end
    end

    context 'when an exception occurs during push_to_central' do
      let(:error_message) { 'Failed to push to central' }
      let(:exception) { StandardError.new(error_message) }

      before do
        allow(worker).to receive(:push_to_central).and_raise(exception)
      end

      it 'logs the error with detailed information' do
        expect { worker.send(:push_migrated_ticket_to_central, ticket, skill_id) }.to raise_error(exception)
        expect(Rails.logger).to have_received(:error) do |message|
          expect(message).to include("Error occurred while pushing payload for skill migration - ticket #{ticket.id}, account - #{account.id}")
          expect(message).to include("error #{exception.inspect}")
          expect(message).to include('backtrace')
        end
      end

      it 're-raises the exception' do
        expect { worker.send(:push_migrated_ticket_to_central, ticket, skill_id) }.to raise_error(exception)
      end
    end
  end

  describe '#push_to_central' do
    let(:model_properties) do
      {
        event_uuid: event_uuid,
        payload_type: 'ticket_sync',
        central_properties: { id: ticket_id }
      }
    end
    let(:expected_payload) do
      {
        params: model_properties,
        version: 2
      }
    end
    let(:thread_message_uuid) { 'thread-uuid-456' }

    before do
      Thread.current[:message_uuid] = thread_message_uuid
    end

    after do
      Thread.current[:message_uuid] = nil
    end

    context 'when push is successful' do
      it 'creates payload with correct structure' do
        worker.send(:push_to_central, model_properties)
        # Verify the payload structure
        expect(FreshpipeServices::PushToCentral).to have_received(:new).with(:central_v2)
      end

      it 'symbolizes payload params keys' do
        expect(model_properties).to receive(:deep_symbolize_keys!)
        worker.send(:push_to_central, model_properties)
      end

      it 'builds payload with symbolized params' do
        worker.send(:push_to_central, model_properties)
        expect(central_service).to have_received(:build_payload).with(model_properties)
      end

      it 'makes the request to central' do
        worker.send(:push_to_central, model_properties)
        expect(central_service).to have_received(:make_request)
      end

      it 'logs the central operation' do
        expected_log_message = "euid:#{event_uuid}-ticket_sync,ruid:#{thread_message_uuid},a:#{account.id},id:#{ticket_id},pl:ticket_sync"
        worker.send(:push_to_central, model_properties)
        expect(FsLogger).to have_received(:central).with(expected_log_message)
      end
    end

    context 'when central service creation fails' do
      let(:exception) { StandardError.new('Service creation failed') }

      before do
        allow(FreshpipeServices::PushToCentral).to receive(:new).and_raise(exception)
      end

      it 'raises the exception' do
        expect { worker.send(:push_to_central, model_properties) }.to raise_error(exception)
      end
    end

    context 'when build_payload fails' do
      let(:exception) { StandardError.new('Build payload failed') }

      before do
        allow(central_service).to receive(:build_payload).and_raise(exception)
      end

      it 'raises the exception' do
        expect { worker.send(:push_to_central, model_properties) }.to raise_error(exception)
      end
    end

    context 'when make_request fails' do
      let(:exception) { StandardError.new('Request failed') }

      before do
        allow(central_service).to receive(:make_request).and_raise(exception)
      end

      it 'raises the exception' do
        expect { worker.send(:push_to_central, model_properties) }.to raise_error(exception)
      end
    end

    context 'when Thread.current[:message_uuid] is nil' do
      before do
        Thread.current[:message_uuid] = nil
      end

      it 'logs with nil ruid' do
        expected_log_message = "euid:#{event_uuid}-ticket_sync,ruid:,a:#{account.id},id:#{ticket_id},pl:ticket_sync"
        worker.send(:push_to_central, model_properties)
        expect(FsLogger).to have_received(:central).with(expected_log_message)
      end
    end
  end

  describe '#collect_model_changes' do
    let(:expected_changes) do
      {
        skill_id: [
          Enrichment::Constant::DONT_CARE_VALUE,
          skill_id
        ]
      }
    end

    it 'returns skill_id changes in correct format' do
      result = worker.send(:collect_model_changes, skill_id)
      expect(result).to eq(expected_changes)
    end

    it 'uses DONT_CARE_VALUE as the previous value' do
      result = worker.send(:collect_model_changes, skill_id)
      expect(result[:skill_id][0]).to eq(Enrichment::Constant::DONT_CARE_VALUE)
    end

    it 'uses the provided skill_id as the new value' do
      result = worker.send(:collect_model_changes, skill_id)
      expect(result[:skill_id][1]).to eq(skill_id)
    end

    context 'when skill_id is nil' do
      it 'handles nil skill_id' do
        result = worker.send(:collect_model_changes, nil)
        expected = {
          skill_id: [
            Enrichment::Constant::DONT_CARE_VALUE,
            nil
          ]
        }
        expect(result).to eq(expected)
      end
    end

    context 'when skill_id is a string' do
      let(:string_skill_id) { '456' }

      it 'handles string skill_id' do
        result = worker.send(:collect_model_changes, string_skill_id)
        expected = {
          skill_id: [
            Enrichment::Constant::DONT_CARE_VALUE,
            string_skill_id
          ]
        }
        expect(result).to eq(expected)
      end
    end

    context 'when skill_id is zero' do
      let(:zero_skill_id) { 0 }

      it 'handles zero skill_id' do
        result = worker.send(:collect_model_changes, zero_skill_id)
        expected = {
          skill_id: [
            Enrichment::Constant::DONT_CARE_VALUE,
            zero_skill_id
          ]
        }
        expect(result).to eq(expected)
      end
    end
  end

  describe 'integration test' do
    let(:full_model_properties) do
      {
        event_uuid: nil,
        payload_type: 'ticket_sync',
        central_properties: { id: ticket_id },
        central_changes: { model_changes: {} }
      }
    end

    before do
      allow(ticket).to receive(:collect_properties_v2).and_return(full_model_properties)
      # Don't mock the private methods to test full integration
      allow(FreshpipeServices::PushToCentral).to receive(:new).and_return(central_service)
      allow(central_service).to receive(:build_payload)
      allow(central_service).to receive(:make_request)
      Thread.current[:message_uuid] = 'integration-test-uuid'
    end

    after do
      Thread.current[:message_uuid] = nil
    end

    it 'executes the complete workflow successfully' do
      worker.perform(job_args)

      # Verify the complete flow
      expect(account.tickets).to have_received(:find_by).with(id: ticket_id)
      expect(ticket).to have_received(:collect_properties_v2).with(payload_type: 'ticket_sync')
      expect(UUIDTools::UUID).to have_received(:timestamp_create)
      expect(FreshpipeServices::PushToCentral).to have_received(:new).with(:central_v2)
      expect(central_service).to have_received(:build_payload)
      expect(central_service).to have_received(:make_request)
      expect(FsLogger).to have_received(:central)
      expect(Rails.logger).not_to have_received(:error)
    end
  end
end
