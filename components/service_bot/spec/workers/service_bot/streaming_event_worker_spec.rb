# frozen_string_literal: true

require 'spec_helper'

describe ServiceBot::StreamingEventWorker, type: :worker do
  let(:channel_context) { { fs_request_id: 'abc-123', user_email: 'user@example.com' } }
  let(:params) { { channel_context: channel_context, to: 'sample@freshservice.com' }.with_indifferent_access }
  let(:sequence) { 2 }
  let(:retries) { 0 }
  let(:args) { { params: params, handler_class: 'ServiceBot::Msteams::LoadingIntentHandler', sequence: sequence, retries: retries } }
  let(:worker) { described_class.new }

  let(:processor) { instance_double(ServiceBot::StreamingEventProcessor) }

  before do
    allow(ServiceBot::StreamingEventProcessor).to receive(:new).and_return(processor)
    allow(processor).to receive(:process)
  end

  describe '#perform' do
    it 'creates StreamingEventProcessor with correct parameters' do
      expect(ServiceBot::StreamingEventProcessor).to receive(:new).with(
        params: params,
        handler_class: 'ServiceBot::Msteams::LoadingIntentHandler',
        sequence: sequence,
        retries: retries
      )
      worker.perform(args)
    end

    it 'calls process on the processor' do
      worker.perform(args)
      expect(processor).to have_received(:process)
    end

    context 'with different parameters' do
      let(:custom_args) { { params: { custom: 'data' }, handler_class: 'ServiceBot::Slack::LoadingIntentHandler', sequence: 5, retries: 2 } }

      it 'passes all parameters correctly to processor' do
        expect(ServiceBot::StreamingEventProcessor).to receive(:new).with(
          params: { custom: 'data' },
          handler_class: 'ServiceBot::Slack::LoadingIntentHandler',
          sequence: 5,
          retries: 2
        )
        worker.perform(custom_args)
      end
    end

    context 'when processor raises an error' do
      before do
        allow(processor).to receive(:process).and_raise(StandardError, 'test error')
      end

      it 'allows the error to bubble up' do
        expect { worker.perform(args) }.to raise_error(StandardError, 'test error')
      end
    end
  end

  describe 'Sidekiq configuration' do
    it 'has correct queue configuration' do
      expect(described_class.sidekiq_options_hash['queue']).to eq(:freshchannel_config)
    end

    it 'has retry disabled' do
      expect(described_class.sidekiq_options_hash['retry']).to be false
    end
  end

  describe 'integration with processor' do
    let(:real_processor) { ServiceBot::StreamingEventProcessor.new(params: params, handler_class: 'ServiceBot::Msteams::LoadingIntentHandler', sequence: sequence, retries: retries) }

    before do
      allow(ServiceBot::StreamingEventProcessor).to receive(:new).and_return(real_processor)
      allow(real_processor).to receive(:process)
    end

    it 'delegates processing to StreamingEventProcessor' do
      worker.perform(args)
      expect(real_processor).to have_received(:process)
    end

    context 'when using real processor (without mocking)' do
      let(:handler) { instance_double(ServiceBot::Msteams::LoadingIntentHandler) }

      before do
        allow(ServiceBot::StreamingEventProcessor).to receive(:new).and_call_original
        allow(ServiceBot::Msteams::LoadingIntentHandler).to receive(:new).with(params: params).and_return(handler)
        allow(SidekiqWorker).to receive(:enqueue)
        allow(SidekiqWorker).to receive(:enqueue_in)
        allow(handler).to receive(:skip_streaming?).and_return(false)
        allow(handler).to receive(:stream_error?).and_return(false)
        allow(handler).to receive(:emit_streaming_event)
      end

      it 'successfully processes through the real processor' do
        expect { worker.perform(args) }.not_to raise_error
        expect(handler).to have_received(:emit_streaming_event).with(sequence)
      end
    end
  end
end
