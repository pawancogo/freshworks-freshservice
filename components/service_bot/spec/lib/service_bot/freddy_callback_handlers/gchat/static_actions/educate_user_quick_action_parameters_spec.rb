# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::EducateUserQuickActionParameters, type: :unit do
  let(:base_params) do
    {
      message_id: 'trace-id-123',
      conversation_id: 'conv-456',
      channel_context: {
        channel_unique_id: 'spaces/AAAAxxx',
        group_id: '33000005005',
        channel_thread_id: 'thread-789',
        channel_message_id: 'msg-001'
      }
    }.with_indifferent_access
  end

  describe '.parameter_json_for' do
    it 'builds a compact JSON string with all context fields' do
      result = JSON.parse(described_class.parameter_json_for(base_params, query_text: 'show my tickets'))

      expect(result['query_text']).to eq('show my tickets')
      expect(result['trace_id']).to eq('trace-id-123')
      expect(result['conversation_id']).to eq('conv-456')
      expect(result['channel_unique_id']).to eq('spaces/AAAAxxx')
      expect(result['group_id']).to eq('33000005005')
    end

    it 'prefers channel_thread_id over channel_message_id for parent_thread_id' do
      result = JSON.parse(described_class.parameter_json_for(base_params, query_text: 'q'))
      expect(result['parent_thread_id']).to eq('thread-789')
    end

    it 'falls back to channel_message_id when channel_thread_id is nil' do
      params = base_params.deep_dup
      params[:channel_context][:channel_thread_id] = nil
      result = JSON.parse(described_class.parameter_json_for(params, query_text: 'q'))
      expect(result['parent_thread_id']).to eq('msg-001')
    end

    it 'omits nil keys via compact' do
      params = {
        message_id: 'tid',
        conversation_id: nil,
        channel_context: {}
      }.with_indifferent_access
      result = JSON.parse(described_class.parameter_json_for(params, query_text: 'q'))
      expect(result).not_to have_key('conversation_id')
      expect(result).not_to have_key('channel_unique_id')
      expect(result).not_to have_key('group_id')
      expect(result).not_to have_key('parent_thread_id')
    end

    it 'handles missing channel_context gracefully' do
      params = { message_id: 'tid', conversation_id: 'conv' }.with_indifferent_access
      expect { described_class.parameter_json_for(params, query_text: 'q') }.not_to raise_error
    end
  end

  describe '.template_parameter_values' do
    before do
      allow(I18n).to receive(:t).with('integrations.service_bot.gchat.quick_action_my_open_tickets').and_return('My Open Tickets')
      allow(I18n).to receive(:t).with('integrations.service_bot.gchat.quick_action_my_approvals').and_return('My Approvals')
    end

    it 'returns hash with gchat_my_open_tickets_action_parameter_value key' do
      result = described_class.template_parameter_values(base_params)
      expect(result).to have_key(:gchat_my_open_tickets_action_parameter_value)
    end

    it 'returns hash with gchat_my_approvals_action_parameter_value key' do
      result = described_class.template_parameter_values(base_params)
      expect(result).to have_key(:gchat_my_approvals_action_parameter_value)
    end

    it 'embeds correct query_text for open tickets action' do
      result = described_class.template_parameter_values(base_params)
      parsed = JSON.parse(result[:gchat_my_open_tickets_action_parameter_value])
      expect(parsed['query_text']).to eq('My Open Tickets')
    end

    it 'embeds correct query_text for approvals action' do
      result = described_class.template_parameter_values(base_params)
      parsed = JSON.parse(result[:gchat_my_approvals_action_parameter_value])
      expect(parsed['query_text']).to eq('My Approvals')
    end

    it 'both values are valid JSON strings' do
      result = described_class.template_parameter_values(base_params)
      expect { JSON.parse(result[:gchat_my_open_tickets_action_parameter_value]) }.not_to raise_error
      expect { JSON.parse(result[:gchat_my_approvals_action_parameter_value]) }.not_to raise_error
    end
  end
end
