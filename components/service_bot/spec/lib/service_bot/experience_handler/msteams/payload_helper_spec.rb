# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::ExperienceHandler::Msteams::PayloadHelper, type: :unit do
  let(:helper_class) do
    Class.new do
      include ServiceBot::ExperienceHandler::Msteams::PayloadHelper
      attr_accessor :params
    end
  end

  let(:helper) { helper_class.new }

  let(:base_action_block) do
    {
      group_id: nil,
      payload_type: 'submit',
      action_id: 'message',
      payload: {
        replyToId: '1618518527644',
        conversation: { id: 'test=1' },
        value: value
      }
    }
  end

  let(:base_params) do
    {
      app_users: [{ profile: { profile_unique_id: 'agent@example.com' } }],
      client: { channel_id: '7839866231326603920' },
      channel_type: 'MS_TEAMS',
      action_block: base_action_block
    }.with_indifferent_access
  end

  before do
    helper.params = base_params
    allow(User).to receive(:current).and_return(instance_double(User, email: 'agent@example.com'))
  end

  describe '#payload_value nested context (Teams feedback / Agent Studio delete path)' do
    context 'when value includes context (production-shaped fixture)' do
      let(:value) do
        {
          'conversation_id' => 'b075179c-c9cb-4e24-9c9a-3ef432279aa9',
          'context' => {
            'channel_type' => 'MS_TEAMS',
            'group_id' => nil,
            'channel_thread_id' => '1',
            'user_email' => 'agent@example.com'
          }
        }
      end

      it 'exposes context for MessagePayloadFactory delete payloads' do
        expect(helper.payload_value['context']['channel_type']).to eq('MS_TEAMS')
        expect(helper.payload_value['context']['user_email']).to eq('agent@example.com')
      end
    end
  end
end
