# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Portal::Builders::ThumbsDownActionBuilder, type: :unit do
  subject(:builder) { described_class.new(params: params) }

  describe '#build' do
    context 'when params have only conversation_id (no payload from FeedbackBuilder)' do
      let(:params) { { conversation_id: '123', feedback_button_payload: {} } }

      it 'returns action with id, text, type and data' do
        result = builder.build
        expect(result).to include(:id, :text, :type, :data)
        expect(result[:id]).to eq('FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_SUPPORT_PORTAL_NO')
        expect(result[:text]).to eq('👎')
        expect(result[:type]).to eq('button')
        expect(result[:data]).to eq(conversation_id: '123')
      end
    end

    context 'when params include rts_channel' do
      let(:params) { { conversation_id: '123', rts_channel: 'rts-channel-1', feedback_button_payload: {} } }

      it 'includes rts_channel in data' do
        result = builder.build
        expect(result[:data]).to eq(conversation_id: '123', rts_channel: 'rts-channel-1')
      end
    end

    context 'when rts_channel is nil' do
      let(:params) { { conversation_id: '123', rts_channel: nil, feedback_button_payload: {} } }

      it 'omits rts_channel from data via compact' do
        result = builder.build
        expect(result[:data]).to eq(conversation_id: '123')
        expect(result[:data]).not_to have_key(:rts_channel)
      end
    end

    context 'when params have feedback_button_payload' do
      let(:params) do
        {
          conversation_id: 'conv-1',
          feedback_button_payload: {
            refIds: %w[ref-1],
            responseId: 'resp-1',
            userQuery: 'how to reset?',
            uuid: 'uuid-1'
          }
        }
      end

      it 'merges payload into data' do
        result = builder.build
        expect(result[:data][:conversation_id]).to eq('conv-1')
        expect(result[:data][:refIds]).to eq(%w[ref-1])
        expect(result[:data][:responseId]).to eq('resp-1')
        expect(result[:data][:userQuery]).to eq('how to reset?')
        expect(result[:data][:uuid]).to eq('uuid-1')
      end
    end

  end
end
