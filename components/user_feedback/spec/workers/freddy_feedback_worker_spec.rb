# frozen_string_literal: true
require_relative '../spec_helper'

RSpec.describe FreddyFeedbackWorker, type: :worker do

    let(:feedback_data) do
      {
        account_id: 1,
        user_id: 2,
        prompt_io_trace_id: 'some_prompt',
        sentiment: 'positive',
        selected_feedback: 'useful',
        event_timestamp: Time.now.utc.iso8601(3),
        additional_feedback: 'Great feature!'
      }
    end

    let(:payload) { { feedback_data: feedback_data } }

    let(:mock_service) { instance_double(FreshpipeServices::PushToCentral) }

    before do
      allow(FreshpipeServices::PushToCentral).to receive(:new).and_return(mock_service)
      allow(mock_service).to receive(:perform)
      allow(CentralBlueprint).to receive(:render_as_hash).and_return({ processed_data: true })
    end

    it 'queues the job' do
      described_class.perform_async(payload)
      expect(described_class.jobs.size).to eq(1) # Directly check job queue size
    end

    it 'executes the job and calls FreshpipeServices::PushToCentral' do
      expect(mock_service).to receive(:perform)
      described_class.new.perform(payload)
    end

    it 'calls CentralBlueprint.render_as_hash with correct parameters' do
      worker = described_class.new
      worker.instance_variable_set(:@args, payload.deep_symbolize_keys)
      expect(CentralBlueprint).to receive(:render_as_hash).with(feedback_data, anything)
      worker.central_payload
    end

    it 'returns the correct central blueprint options' do
      worker = described_class.new
      worker.instance_variable_set(:@args, payload.deep_symbolize_keys)
      options = worker.central_blueprint_options
      expect(options[:central_properties]).to eq(feedback_data)
      expect(options[:event_uuid]).not_to be_nil
      expect(options[:event_timestamp]).not_to be_nil
    end
  end
