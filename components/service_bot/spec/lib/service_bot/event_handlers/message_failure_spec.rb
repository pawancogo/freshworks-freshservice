# frozen_string_literal: true

require 'spec_helper'

describe ServiceBot::EventHandlers::MessageFailure, type: :unit do
  let(:account) { instance_double(Account, id: 123) }
  let(:params) { { item: { ext_ch_msg_id: 'thread-123', reference_id: 'TYPING:ref-123' } } }
  let(:input) { { params: params } }
  let(:mock_handler) { instance_double(ServiceBot::MessageFailureHandler::Streaming) }

  subject(:handler) { described_class.new(input) }

  before do
    allow(Account).to receive(:current).and_return(account)
  end

  describe '#call' do
    context 'when event is valid' do
      before do
        allow(ServiceBot::MessageFailureHandler::Streaming).to receive(:new).with(params: params).and_return(mock_handler)
        allow(mock_handler).to receive(:call)
      end

      it 'calls the appropriate action handler' do
        expect(ServiceBot::MessageFailureHandler::Streaming).to receive(:new).with(params: params)
        expect(mock_handler).to receive(:call)
        handler.call
      end
    end

    context 'when event is invalid' do
      context 'when thread_id is missing' do
        let(:params) { { item: { ext_ch_msg_id: nil, reference_id: 'TYPING:ref-123' } } }

        it 'does not call any action handler' do
          expect(ServiceBot::MessageFailureHandler::Streaming).not_to receive(:new)
          handler.call
        end
      end

      context 'when reference_id is missing' do
        let(:params) { { item: { ext_ch_msg_id: 'thread-123', reference_id: nil } } }

        it 'does not call any action handler' do
          expect(ServiceBot::MessageFailureHandler::Streaming).not_to receive(:new)
          handler.call
        end
      end

      context 'when action_type is not found' do
        let(:params) { { item: { ext_ch_msg_id: 'thread-123', reference_id: 'UNKNOWN:ref-123' } } }

        it 'does not call any action handler' do
          expect(ServiceBot::MessageFailureHandler::Streaming).not_to receive(:new)
          handler.call
        end
      end
    end
  end

  describe 'private methods' do
    describe '#valid_event?' do
      context 'when all required fields are present' do
        it 'returns true' do
          expect(handler.send(:valid_event?)).to be_truthy
        end
      end

      context 'when thread_id is missing' do
        let(:params) { { item: { ext_ch_msg_id: nil, reference_id: 'TYPING:ref-123' } } }

        it 'returns false' do
          expect(handler.send(:valid_event?)).to be_falsey
        end
      end

      context 'when reference_id is missing' do
        let(:params) { { item: { ext_ch_msg_id: 'thread-123', reference_id: nil } } }

        it 'returns false' do
          expect(handler.send(:valid_event?)).to be_falsey
        end
      end

      context 'when action_type is not found' do
        let(:params) { { item: { ext_ch_msg_id: 'thread-123', reference_id: 'UNKNOWN:ref-123' } } }

        it 'returns false' do
          expect(handler.send(:valid_event?)).to be_falsey
        end
      end
    end

    describe '#action_type' do
      context 'when reference_id_type is TYPING' do
        let(:params) { { item: { reference_id: 'TYPING:ref-123' } } }

        it 'returns the Streaming handler class' do
          expect(handler.send(:action_type)).to eq(ServiceBot::MessageFailureHandler::Streaming)
        end
      end

      context 'when reference_id_type is unknown' do
        let(:params) { { item: { reference_id: 'UNKNOWN:ref-123' } } }

        it 'returns nil' do
          expect(handler.send(:action_type)).to be_nil
        end
      end
    end

    describe '#thread_id' do
      it 'returns the ext_ch_msg_id from params' do
        expect(handler.send(:thread_id)).to eq('thread-123')
      end

      context 'when ext_ch_msg_id is nil' do
        let(:params) { { item: { ext_ch_msg_id: nil } } }

        it 'returns nil' do
          expect(handler.send(:thread_id)).to be_nil
        end
      end
    end

    describe '#reference_id' do
      it 'returns the split reference_id' do
        expect(handler.send(:reference_id)).to eq(%w[TYPING ref-123])
      end

      context 'when reference_id is nil' do
        let(:params) { { item: { reference_id: nil } } }

        it 'returns nil' do
          expect(handler.send(:reference_id)).to be_nil
        end
      end

      context 'when reference_id contains multiple colons' do
        let(:params) { { item: { reference_id: 'TYPING:ref:123:extra' } } }

        it 'splits on all colons' do
          expect(handler.send(:reference_id)).to eq(%w[TYPING ref 123 extra])
        end
      end

      context 'when reference_id contains no colons' do
        let(:params) { { item: { reference_id: 'TYPING_WITHOUT_COLON' } } }

        it 'returns array with single element' do
          expect(handler.send(:reference_id)).to eq(['TYPING_WITHOUT_COLON'])
        end
      end
    end

    describe '#reference_id_type' do
      context 'when reference_id does not contain colon' do
        let(:params) { { item: { reference_id: 'TYPING_WITHOUT_COLON' } } }

        it 'returns the entire reference_id' do
          expect(handler.send(:reference_id_type)).to eq('TYPING_WITHOUT_COLON')
        end
      end

      context 'when reference_id contains colon' do
        let(:params) { { item: { reference_id: 'TYPING:ref-123' } } }

        it 'returns the part before the first colon' do
          expect(handler.send(:reference_id_type)).to eq('TYPING')
        end
      end

      context 'when reference_id contains multiple colons' do
        let(:params) { { item: { reference_id: 'TYPING:ref:123:extra' } } }

        it 'returns the part before the first colon' do
          expect(handler.send(:reference_id_type)).to eq('TYPING')
        end
      end
    end
  end

  describe 'ACTIONS constant' do
    it 'maps TYPING to ServiceBot::MessageFailureHandler::Streaming' do
      expect(described_class::ACTIONS['TYPING']).to eq(ServiceBot::MessageFailureHandler::Streaming)
      expect(described_class::ACTIONS[:TYPING]).to eq(ServiceBot::MessageFailureHandler::Streaming)
    end
  end
end
