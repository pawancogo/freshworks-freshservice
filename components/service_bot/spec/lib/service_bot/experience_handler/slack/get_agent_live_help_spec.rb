# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::ExperienceHandler::Slack::GetAgentLiveHelp, type: :service do
  let(:trace_id) { SecureRandom.uuid }
  let(:conversation_id) { SecureRandom.hex(8) }

  let(:button_action_value) do
    { 'trace_id' => trace_id, 'conversation_id' => conversation_id }
  end

  let(:payload_value) do
    { 'trace_id' => 'fallback-trace-id' }
  end

  let(:params) do
    {
      channel_type: 'SLACK',
      action_block: { action_id: action_id },
      button_action_value: button_action_value,
      payload_value: payload_value
    }
  end

  subject(:handler) { described_class.new(params: params) }

  before do
    # Stub ModalStateHelper methods to simplify
    allow(handler).to receive(:button_action_value).and_return(button_action_value)
    allow(handler).to receive(:payload_value).and_return(payload_value)

    # Stub constant used for event_source
    stub_const('ServiceBot::EVENT_SOURCE', { slack: 'slack_event' })

    # Stub the Freddy feedback service
    allow(ServiceBot::Freddy::Feedback).to receive(:new).and_call_original
  end

  describe '#call' do
    context 'when helpful action id is triggered (in group)' do
      let(:action_id) { 'FS_SERVICE_BOT_SLACK_AGENT_LIVE_HELP_IN_GROUP' }

      it 'sends feedback to Freddy with helpful=false' do
        feedback_instance = instance_double(ServiceBot::Freddy::Feedback, call: true)
        expect(ServiceBot::Freddy::Feedback).to receive(:new).with(
          hash_including(
            trace_id: trace_id,
            property: :agent_live_help_clicked,
            params: hash_including(
              event_source: 'slack_event',
              is_helpful: false,
              conversation_id: conversation_id
            )
          )
        ).and_return(feedback_instance)

        handler.call
      end
    end

    context 'when unhelpful action id is triggered' do
      let(:action_id) { 'SOME_OTHER_ACTION' }

      it 'sends feedback to Freddy with helpful=true' do
        feedback_instance = instance_double(ServiceBot::Freddy::Feedback, call: true)
        expect(ServiceBot::Freddy::Feedback).to receive(:new).with(
          hash_including(
            trace_id: trace_id,
            property: :agent_live_help_clicked,
            params: hash_including(is_helpful: true)
          )
        ).and_return(feedback_instance)

        handler.call
      end
    end
  end

  describe '#helpful?' do
    context 'when action_id is FS_SERVICE_BOT_SLACK_AGENT_LIVE_HELP_IN_DM' do
      let(:action_id) { 'FS_SERVICE_BOT_SLACK_AGENT_LIVE_HELP_IN_DM' }
      it 'returns true' do
        expect(handler.send(:helpful?)).to eq(true)
      end
    end

    context 'when action_id is not one of the helpful IDs' do
      let(:action_id) { 'RANDOM_ACTION' }
      it 'returns false' do
        expect(handler.send(:helpful?)).to eq(false)
      end
    end
  end

  describe '#feedback_params' do
    let(:action_id) { 'FS_SERVICE_BOT_SLACK_AGENT_LIVE_HELP_IN_GROUP' }

    it 'includes correct event_source and conversation_id' do
      result = handler.send(:feedback_params)
      expect(result[:event_source]).to eq('slack_event')
      expect(result[:conversation_id]).to eq(conversation_id)
      expect(result[:is_helpful]).to be(false)
    end
  end

  describe '#action_id' do
    let(:action_id) { 'FS_SERVICE_BOT_SLACK_AGENT_LIVE_HELP_IN_GROUP' }

    it 'extracts the action_id correctly from params' do
      expect(handler.send(:action_id)).to eq(action_id)
    end
  end
end
