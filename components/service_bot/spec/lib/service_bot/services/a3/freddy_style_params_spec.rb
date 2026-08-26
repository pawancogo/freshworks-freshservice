# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::Services::A3::FreddyStyleParams, type: :unit do
  def build_params(message_source_type:, markdown_text: 'user query in slack')
    {
      metadata: {
        channel_context: {
          markdown_text: markdown_text,
          conversation_id: 'conv-1'
        }
      },
      intent_params: {
        messages: [
          { message_source_type: message_source_type }
        ]
      }
    }.with_indifferent_access
  end

  describe '.build' do
    it 'returns channel_context and a single response with intent_meta and query_text from channel markdown_text' do
      params = build_params(message_source_type: 'SMALL_TALK', markdown_text: 'Need VPN help')

      result = described_class.build(params)

      expect(result[:channel_context]).to eq(params[:metadata][:channel_context])
      expect(result[:responses].size).to eq(1)
      entry = result[:responses].first
      expect(entry[:intent_meta]).to eq({})
      expect(entry[:intent_type]).to eq('smalltalk')
      expect(entry[:query_text]).to eq('Need VPN help')
    end

    it 'maps SHOW_MY_TICKETS to static_actions' do
      params = build_params(message_source_type: 'SHOW_MY_TICKETS')
      result = described_class.build(params)
      expect(result[:responses].first[:intent_type]).to eq('static_actions')
    end

    it 'drops nil query_text via compact when markdown_text is absent' do
      params = build_params(message_source_type: 'UNKNOWN', markdown_text: nil)
      result = described_class.build(params)
      entry = result[:responses].first
      expect(entry).not_to have_key(:query_text)
      expect(entry[:intent_type]).to eq('unknown')
    end

    it 'initializes through BaseIntent so params are normalized' do
      params = build_params(message_source_type: 'FORM_FALLBACK')
      instance = described_class.new(params)
      expect(instance.send(:first_message)[:message_source_type]).to eq('FORM_FALLBACK')
    end
  end
end
