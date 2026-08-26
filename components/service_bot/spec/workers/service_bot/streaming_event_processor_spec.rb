# frozen_string_literal: true

require 'spec_helper'

describe ServiceBot::StreamingEventProcessor, type: :service do
  let(:channel_context) { { fs_request_id: 'abc-123', user_email: 'user@example.com' } }
  let(:params) { { channel_context: channel_context, to: 'sample@freshservice.com' }.with_indifferent_access }
  let(:sequence) { 2 }
  let(:retries) { 0 }
  let(:handler_class) { 'ServiceBot::Msteams::LoadingIntentHandler' }
  let(:processor) { described_class.new(params: params, handler_class: handler_class, sequence: sequence, retries: retries) }

  let(:handler) { instance_double(ServiceBot::Msteams::LoadingIntentHandler) }

  before do
    allow(ServiceBot::Msteams::LoadingIntentHandler).to receive(:new).with(params: params).and_return(handler)
    allow(SidekiqWorker).to receive(:enqueue)
    allow(SidekiqWorker).to receive(:enqueue_in)
    allow(Rails.logger).to receive(:info)
    allow(handler).to receive(:skip_streaming?).and_return(false)
    allow(handler).to receive(:stream_error?).and_return(false)
    allow(handler).to receive(:emit_streaming_event)
  end

  describe '#initialize' do
    it 'sets params with indifferent access' do
      string_params = { 'channel_context' => { 'fs_request_id' => 'test' } }
      processor = described_class.new(params: string_params, handler_class: handler_class, sequence: sequence, retries: retries)
      result_params = processor.instance_variable_get(:@params)
      expect(result_params).to be_a(ActiveSupport::HashWithIndifferentAccess)
      expect(result_params[:channel_context][:fs_request_id]).to eq('test')
    end

    it 'constantizes handler_class string' do
      expect(processor.instance_variable_get(:@handler_class)).to eq(ServiceBot::Msteams::LoadingIntentHandler)
    end

    it 'sets sequence and retries' do
      expect(processor.instance_variable_get(:@sequence)).to eq(sequence)
      expect(processor.instance_variable_get(:@retries)).to eq(retries)
    end
  end

  describe '#process' do
    it 'creates handler with correct params' do
      expect(ServiceBot::Msteams::LoadingIntentHandler).to receive(:new).with(params: params)
      processor.process
    end

    context 'with MS Teams handler' do
      it 'uses the MS Teams handler class' do
        expect(ServiceBot::Msteams::LoadingIntentHandler).to receive(:new).with(params: params)
        processor.process
      end

      it 'calls methods on the correct handler' do
        processor.process
        expect(handler).to have_received(:emit_streaming_event).with(sequence)
      end
    end

    context 'with Slack handler' do
      let(:handler_class) { 'ServiceBot::Slack::LoadingIntentHandler' }
      let(:slack_handler) { instance_double(ServiceBot::Slack::LoadingIntentHandler) }

      before do
        allow(ServiceBot::Slack::LoadingIntentHandler).to receive(:new).with(params: params).and_return(slack_handler)
        allow(slack_handler).to receive(:skip_streaming?).and_return(false)
        allow(slack_handler).to receive(:stream_error?).and_return(false)
        allow(slack_handler).to receive(:emit_streaming_event)
      end

      it 'uses the Slack handler class' do
        expect(ServiceBot::Slack::LoadingIntentHandler).to receive(:new).with(params: params)
        processor.process
      end

      it 'calls methods on the correct handler' do
        processor.process
        expect(slack_handler).to have_received(:emit_streaming_event).with(sequence)
      end
    end

    context 'when handler_class is not provided' do
      let(:handler_class) { nil }

      it 'raises an error' do
        expect { processor.process }.to raise_error(NoMethodError)
      end
    end

    context 'when sequence exceeds TYPING_EVENTS_COUNT' do
      let(:sequence) { ServiceBot::TYPING_EVENTS_COUNT + 1 }

      it 'returns early without processing' do
        processor.process
        expect(handler).not_to have_received(:skip_streaming?)
        expect(handler).not_to have_received(:stream_error?)
        expect(handler).not_to have_received(:emit_streaming_event)
        expect(SidekiqWorker).not_to have_received(:enqueue)
        expect(SidekiqWorker).not_to have_received(:enqueue_in)
      end
    end

    context 'when sequence equals TYPING_EVENTS_COUNT' do
      let(:sequence) { ServiceBot::TYPING_EVENTS_COUNT }

      it 'processes but does not schedule next sequence' do
        processor.process
        expect(handler).to have_received(:emit_streaming_event).with(sequence)
        expect(SidekiqWorker).not_to have_received(:enqueue_in)
      end
    end

    context 'when handler.skip_streaming? returns true' do
      before { allow(handler).to receive(:skip_streaming?).and_return(true) }

      it 'returns early without processing' do
        processor.process
        expect(handler).not_to have_received(:stream_error?)
        expect(handler).not_to have_received(:emit_streaming_event)
        expect(SidekiqWorker).not_to have_received(:enqueue)
        expect(SidekiqWorker).not_to have_received(:enqueue_in)
      end
    end

    context 'when handler.stream_error? returns true' do
      before { allow(handler).to receive(:stream_error?).and_return(true) }

      context 'when retries is less than STREAMING_MAX_RETRIES' do
        let(:retries) { ServiceBot::STREAMING_MAX_RETRIES - 1 }

        it 'logs retry message and enqueues retry from sequence 1' do
          processor.process
          expect(Rails.logger).to have_received(:info).with("Stream error for sequence #{sequence}, retrying... #{retries + 1}")
          expect(SidekiqWorker).to have_received(:enqueue).with(
            ServiceBot::StreamingEventWorker,
            { params: params, handler_class: handler_class, sequence: 1, retries: retries + 1 }
          )
        end

        it 'does not emit streaming event or schedule next' do
          processor.process
          expect(handler).not_to have_received(:emit_streaming_event)
          expect(SidekiqWorker).not_to have_received(:enqueue_in)
        end
      end

      context 'when retries equals STREAMING_MAX_RETRIES' do
        let(:retries) { ServiceBot::STREAMING_MAX_RETRIES }

        it 'logs max retries message and gives up' do
          processor.process
          expect(Rails.logger).to have_received(:info).with("Max retries reached for streaming event sequence #{sequence}. Giving up.")
        end

        it 'does not retry, emit event, or schedule next' do
          processor.process
          expect(SidekiqWorker).not_to have_received(:enqueue)
          expect(handler).not_to have_received(:emit_streaming_event)
          expect(SidekiqWorker).not_to have_received(:enqueue_in)
        end
      end

      context 'when retries exceeds STREAMING_MAX_RETRIES' do
        let(:retries) { ServiceBot::STREAMING_MAX_RETRIES + 1 }

        it 'logs max retries message and gives up' do
          processor.process
          expect(Rails.logger).to have_received(:info).with("Max retries reached for streaming event sequence #{sequence}. Giving up.")
        end

        it 'does not retry, emit event, or schedule next' do
          processor.process
          expect(SidekiqWorker).not_to have_received(:enqueue)
          expect(handler).not_to have_received(:emit_streaming_event)
          expect(SidekiqWorker).not_to have_received(:enqueue_in)
        end
      end
    end

    context 'normal flow (no early returns or errors)' do
      it 'emits streaming event' do
        processor.process
        expect(handler).to have_received(:emit_streaming_event).with(sequence)
      end

      context 'when sequence is less than TYPING_EVENTS_COUNT' do
        let(:sequence) { ServiceBot::TYPING_EVENTS_COUNT - 1 }

        it 'schedules next sequence with delay' do
          processor.process
          expect(SidekiqWorker).to have_received(:enqueue_in).with(
            ServiceBot::STREAMING_DELAY,
            ServiceBot::StreamingEventWorker,
            { params: params, handler_class: handler_class, sequence: sequence + 1, retries: retries }
          )
        end
      end

      context 'when sequence equals TYPING_EVENTS_COUNT' do
        let(:sequence) { ServiceBot::TYPING_EVENTS_COUNT }

        it 'does not schedule next sequence' do
          processor.process
          expect(SidekiqWorker).not_to have_received(:enqueue_in)
        end
      end
    end

    context 'parameter handling' do
      it 'calls skip_streaming? with correct sequence' do
        processor.process
        expect(handler).to have_received(:skip_streaming?).with(sequence)
      end

      it 'calls stream_error? with correct sequence' do
        processor.process
        expect(handler).to have_received(:stream_error?).with(sequence)
      end

      it 'calls emit_streaming_event with correct sequence' do
        processor.process
        expect(handler).to have_received(:emit_streaming_event).with(sequence)
      end
    end

    context 'edge cases' do
      context 'when sequence is 1' do
        let(:sequence) { 1 }

        it 'processes normally' do
          processor.process
          expect(handler).to have_received(:emit_streaming_event).with(1)
          expect(SidekiqWorker).to have_received(:enqueue_in).with(
            ServiceBot::STREAMING_DELAY,
            ServiceBot::StreamingEventWorker,
            { params: params, handler_class: handler_class, sequence: 2, retries: retries }
          )
        end
      end

      context 'when retries is 0' do
        let(:retries) { 0 }

        before { allow(handler).to receive(:stream_error?).and_return(true) }

        it 'retries with incremented count' do
          processor.process
          expect(SidekiqWorker).to have_received(:enqueue).with(
            ServiceBot::StreamingEventWorker,
            { params: params, handler_class: handler_class, sequence: 1, retries: 1 }
          )
        end
      end
    end
  end

  describe '#handler (private method)' do
    it 'memoizes the handler instance' do
      first_call = processor.send(:handler)
      second_call = processor.send(:handler)
      expect(first_call).to eq(second_call)
      expect(ServiceBot::Msteams::LoadingIntentHandler).to have_received(:new).once
    end

    it 'creates handler with correct params' do
      processor.send(:handler)
      expect(ServiceBot::Msteams::LoadingIntentHandler).to have_received(:new).with(params: params)
    end

    context 'with different handler classes' do
      let(:handler_class) { 'ServiceBot::Slack::LoadingIntentHandler' }
      let(:slack_handler) { instance_double(ServiceBot::Slack::LoadingIntentHandler) }

      before do
        allow(ServiceBot::Slack::LoadingIntentHandler).to receive(:new).with(params: params).and_return(slack_handler)
      end

      it 'creates the correct handler type' do
        result = processor.send(:handler)
        expect(result).to eq(slack_handler)
        expect(ServiceBot::Slack::LoadingIntentHandler).to have_received(:new).with(params: params)
      end
    end
  end

  describe 'integration scenarios' do
    context 'complete sequence flow' do
      let(:sequence) { 1 }

      it 'can process multiple sequences in order' do
        # First sequence
        first_processor = described_class.new(params: params, handler_class: handler_class, sequence: 1, retries: 0)
        first_processor.process
        expect(handler).to have_received(:emit_streaming_event).with(1)
        expect(SidekiqWorker).to have_received(:enqueue_in).with(
          ServiceBot::STREAMING_DELAY,
          ServiceBot::StreamingEventWorker,
          { params: params, handler_class: handler_class, sequence: 2, retries: 0 }
        )

        # Reset mocks for second sequence
        allow(handler).to receive(:emit_streaming_event)
        allow(SidekiqWorker).to receive(:enqueue_in)

        # Second sequence
        second_processor = described_class.new(params: params, handler_class: handler_class, sequence: 2, retries: 0)
        second_processor.process
        expect(handler).to have_received(:emit_streaming_event).with(2)
        expect(SidekiqWorker).to have_received(:enqueue_in).with(
          ServiceBot::STREAMING_DELAY,
          ServiceBot::StreamingEventWorker,
          { params: params, handler_class: handler_class, sequence: 3, retries: 0 }
        )
      end
    end

    context 'retry flow' do
      before { allow(handler).to receive(:stream_error?).and_return(true) }

      it 'can handle multiple retry attempts' do
        # First retry
        first_processor = described_class.new(params: params, handler_class: handler_class, sequence: sequence, retries: 0)
        first_processor.process
        expect(SidekiqWorker).to have_received(:enqueue).with(
          ServiceBot::StreamingEventWorker,
          { params: params, handler_class: handler_class, sequence: 1, retries: 1 }
        )

        # Reset mocks
        allow(SidekiqWorker).to receive(:enqueue)

        # Second retry
        second_processor = described_class.new(params: params, handler_class: handler_class, sequence: sequence, retries: 1)
        second_processor.process
        expect(SidekiqWorker).to have_received(:enqueue).with(
          ServiceBot::StreamingEventWorker,
          { params: params, handler_class: handler_class, sequence: 1, retries: 2 }
        )
      end
    end

    context 'cross-platform support' do
      let(:slack_handler_class) { 'ServiceBot::Slack::LoadingIntentHandler' }
      let(:slack_handler) { instance_double(ServiceBot::Slack::LoadingIntentHandler) }

      before do
        allow(ServiceBot::Slack::LoadingIntentHandler).to receive(:new).with(params: params).and_return(slack_handler)
        allow(slack_handler).to receive(:skip_streaming?).and_return(false)
        allow(slack_handler).to receive(:stream_error?).and_return(false)
        allow(slack_handler).to receive(:emit_streaming_event)
      end

      it 'can handle both MS Teams and Slack handlers' do
        # MS Teams sequence
        msteams_processor = described_class.new(params: params, handler_class: handler_class, sequence: 1, retries: 0)
        msteams_processor.process
        expect(handler).to have_received(:emit_streaming_event).with(1)

        # Slack sequence
        slack_processor = described_class.new(params: params, handler_class: slack_handler_class, sequence: 1, retries: 0)
        slack_processor.process
        expect(slack_handler).to have_received(:emit_streaming_event).with(1)
      end
    end
  end

  describe 'per-handler total_sequences override' do
    # GChat ships fewer pulses (4) than the global default (5) per product spec. The processor
    # asks the handler for its own +total_sequences+ so each realm can diverge.
    let(:gchat_handler_class) { 'ServiceBot::Gchat::LoadingIntentHandler' }
    let(:gchat_handler) { instance_double(ServiceBot::Gchat::LoadingIntentHandler) }

    before do
      allow(ServiceBot::Gchat::LoadingIntentHandler).to receive(:new).with(params: params).and_return(gchat_handler)
      allow(gchat_handler).to receive(:skip_streaming?).and_return(false)
      allow(gchat_handler).to receive(:stream_error?).and_return(false)
      allow(gchat_handler).to receive(:emit_streaming_event)
      allow(gchat_handler).to receive(:total_sequences).and_return(ServiceBot::TYPING_EVENTS_COUNT_GCHAT)
    end

    it 'stops scheduling the next sequence once the handler-specific count is reached' do
      last_seq = ServiceBot::TYPING_EVENTS_COUNT_GCHAT
      processor = described_class.new(params: params, handler_class: gchat_handler_class, sequence: last_seq, retries: 0)
      processor.process

      expect(gchat_handler).to have_received(:emit_streaming_event).with(last_seq)
      expect(SidekiqWorker).not_to have_received(:enqueue_in)
    end

    it 'returns early before the handler is touched when sequence exceeds the gchat-specific count' do
      beyond = ServiceBot::TYPING_EVENTS_COUNT_GCHAT + 1
      processor = described_class.new(params: params, handler_class: gchat_handler_class, sequence: beyond, retries: 0)
      processor.process

      expect(gchat_handler).not_to have_received(:emit_streaming_event)
      expect(SidekiqWorker).not_to have_received(:enqueue_in)
    end
  end
end
