# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Msteams::CreateServiceRequest::ConfirmationMessagePrivateHandler, type: :unit do
  let(:params) do
    {
      conversation_id: 'conv-1',
      channel_context: {
        scope: 'GROUP',
        user_email: 'agent@example.com',
        channel_type: 'MS_TEAMS',
        group_id: '7839866231326603920'
      },
      ticket: { id: 1 }
    }.with_indifferent_access
  end

  before do
    allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: true))
    allow(ServiceBot::Msteams::SrCreatedMessage).to receive(:new).and_return(instance_double(ServiceBot::Msteams::SrCreatedMessage, call: true))
    allow(ServiceBot::FreddyCallbackHandlers::Msteams::ContextSwitchMessageBuilder).to receive(:new)
      .and_return(instance_double(ServiceBot::FreddyCallbackHandlers::Msteams::ContextSwitchMessageBuilder, call: 'ctx'))
    allow(User).to receive(:current).and_return(double('User', id: 42))
    allow(BaseRedis).to receive(:set_key_and_expiry)
    @agent.make_current
  end

  it 'does not inherit from the Freddy confirmation handler' do
    expect(described_class.superclass).to eq(Object)
  end

  describe 'A3-specific behavior' do
    let(:handler) { described_class.new(params: params) }

    it 'posts channel check-dm message in group scope' do
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: { built: true }).and_return(
        instance_double(ServiceBot::Actions::PostMessage, call: true)
      )
      allow(handler).to receive(:check_dm_payload).and_return({ built: true })
      allow(handler).to receive(:set_va_scope_switch_metadata_in_redis)
      allow(handler).to receive(:notify_user)

      handler.call
    end

    it 'skips channel check-dm message in DM scope' do
      dm_handler = described_class.new(params: params.deep_merge(channel_context: { scope: 'DM' }))
      expect(ServiceBot::Actions::PostMessage).not_to receive(:new)

      allow(dm_handler).to receive(:set_va_scope_switch_metadata_in_redis)
      allow(dm_handler).to receive(:notify_user)

      dm_handler.call
    end

    it 'stores va scope-switch metadata only for group scope' do
      store = instance_double(ServiceBot::VaContextSwitchDataStore, call: true)
      expect(ServiceBot::VaContextSwitchDataStore).to receive(:new).with(params: params).and_return(store)

      handler.send(:set_va_scope_switch_metadata_in_redis)

      dm_handler = described_class.new(params: params.deep_merge(channel_context: { scope: 'DM' }))
      expect(ServiceBot::VaContextSwitchDataStore).not_to receive(:new)
      dm_handler.send(:set_va_scope_switch_metadata_in_redis)
    end

    it 'does not post Freddy context-switch events during call' do
      expect(ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent).not_to receive(:new)

      handler.call
    end

    it 'shows AI disclaimer for group scope without conversational_support flag' do
      expect(ServiceBot::Msteams::SrCreatedMessage).to receive(:new).with(
        params: hash_including(show_ai_disclaimer: true, context_switch_message: 'ctx')
      ).and_return(instance_double(ServiceBot::Msteams::SrCreatedMessage, call: true))

      handler.send(:notify_user)
    end

    it 'includes va scope-switch reference id in check_dm_payload for group scope' do
      ref = ServiceBot.va_scope_switch_ref_id('conv-1')
      factory = instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_channel_payload: { built: true })
      expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
        hash_including(context: hash_including(reference_id: ref))
      ).and_return(factory)

      handler.send(:check_dm_payload)
    end

    it 'returns nil reference_id in va_scope_switch_ref_id for DM scope' do
      dm_handler = described_class.new(params: params.deep_merge(channel_context: { scope: 'DM' }))

      expect(dm_handler.send(:va_scope_switch_ref_id)).to eq(reference_id: nil)
    end

    it 'invokes full call flow including redis metadata store' do
      store = instance_double(ServiceBot::VaContextSwitchDataStore, call: true)
      expect(ServiceBot::VaContextSwitchDataStore).to receive(:new).with(params: params).and_return(store)

      described_class.new(params: params).call
    end
  end
end
