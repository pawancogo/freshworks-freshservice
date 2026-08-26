# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Slack::SrMultiturnIntent::PrivateHandler, type: :unit do
  let(:base_params) do
    {
      conversation_id: 'conv-1',
      channel_context: {
        scope: 'GROUP',
        user_email: 'agent@example.com'
      },
      responses: [{ message_text: "line one\nline two" }]
    }.with_indifferent_access
  end

  before do
    @agent.make_current
  end

  describe 'A3-specific behavior' do
    let(:handler) { described_class.new(params: base_params) }

    it 'enables dm thread support for group scope without querying account flags' do
      allow(Account.current).to receive(:slack_dm_thread_support?)
      allow(Account.current).to receive(:chat_ai_agent_studio_enabled?)

      expect(handler.send(:dm_thread_support_enabled?)).to be(true)
      expect(Account.current).not_to have_received(:slack_dm_thread_support?)
      expect(Account.current).not_to have_received(:chat_ai_agent_studio_enabled?)
    end

    it 'disables dm thread support for DM scope' do
      dm_handler = described_class.new(
        params: base_params.deep_merge(channel_context: { scope: 'DM' })
      )

      expect(dm_handler.send(:dm_thread_support_enabled?)).to be(false)
    end

    it 'does not post Freddy context-switch events during call' do
      expect(ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent).not_to receive(:new)
      allow(handler).to receive(:ask_user_to_check_dm_in_channel)
      allow(handler).to receive(:set_va_scope_switch_metadata_in_redis)
      allow(handler).to receive(:post_multiturn_response)

      handler.call
    end

    it 'always posts multiturn response via streaming' do
      allow(handler).to receive(:payload).and_return({ dm: true })
      expect(ServiceBot::Actions::PostMessage).not_to receive(:new)
      expect(handler).to receive(:post_or_update_message).with({ dm: true }).and_return('streamed')

      expect(handler.send(:post_multiturn_response)).to eq('streamed')
    end

    it 'builds payload with streaming channel context' do
      allow(handler).to receive(:channel_context).and_return({ scope: 'GROUP', stream: true })
      allow(handler).to receive(:va_scope_switch_ref_id).and_return({ reference_id: 'ref-1' })
      allow(handler).to receive(:message).and_return('msg')
      allow(handler).to receive(:context_switch_message).and_return('switch')

      factory = instance_double(ServiceBot::Actions::MessagePayloadFactory, dm_payload: { built: true })
      expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
        hash_including(
          context: { scope: 'GROUP', stream: true, reference_id: 'ref-1' },
          template: :sr_simple_message,
          template_params: { message: 'msg', context_switch_message: 'switch' }
        )
      ).and_return(factory)

      expect(handler.send(:payload)).to eq({ built: true })
    end
  end

  describe '#message' do
    it 'normalizes newlines for Slack markdown' do
      expect(described_class.new(params: base_params).send(:message)).to eq("line one\n\nline two")
    end
  end
end
