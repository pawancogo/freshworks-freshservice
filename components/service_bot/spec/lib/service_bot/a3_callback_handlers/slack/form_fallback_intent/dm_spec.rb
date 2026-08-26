# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Slack::FormFallbackIntent::Dm, type: :unit do
  let(:params) do
    {
      product_ticket_id: 'pt',
      intent_params: {
        messages: [{ message_content: { content: 'hi' }, service_item_data: { catalog_id: 1 } }]
      },
      metadata: {
        channel_context: {
          scope: 'DM',
          conversation_id: 'conv-9',
          channel_type: 'SLACK',
          group_id: 'G1'
        }
      }
    }.with_indifferent_access
  end

  let(:account) do
    instance_double(
      Account,
      id: 1,
      slack_dm_thread_support?: true,
      va_summarize_enabled?: true,
      mee_slack_streaming?: false,
      chat_ai_agent_studio_enabled?: false
    )
  end

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(ServiceBot::FreddyCallbackHandlers::Slack::SrChannelScope).to receive(:new).and_return(double(call: true))
    allow(ServiceBot::FreddyCallbackHandlers::Slack::ContextSwitchMessageBuilder).to receive(:new)
      .with(params: params).and_return(double(call: 'switch-msg'))
  end

  describe '#call' do
    it 'runs channel scope message, optional redis, then posts form fallback (non-streaming)' do
      allow(account).to receive(:mee_slack_streaming?).and_return(false)
      allow(account).to receive(:chat_ai_agent_studio_enabled?).and_return(false)
      factory = instance_double(
        ServiceBot::Actions::MessagePayloadFactory,
        dm_payload: { d: 1 }
      )
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(factory)
      post_double = instance_double(ServiceBot::Actions::PostMessage, call: true)
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: { d: 1 }).and_return(post_double)

      tp_double = double(call: { item_name: 'n' })
      allow(ServiceBot::A3CallbackHandlers::Slack::FormFallbackIntent::TemplateParams).to receive(:new)
        .with(params: params).and_return(tp_double)

      described_class.new(params: params).call
    end

    it 'uses streaming when mee_slack_streaming is enabled' do
      allow(account).to receive(:mee_slack_streaming?).and_return(true)
      allow(account).to receive(:chat_ai_agent_studio_enabled?).and_return(false)
      allow(ServiceBot::A3CallbackHandlers::Slack::FormFallbackIntent::TemplateParams).to receive(:new)
        .and_return(double(call: { tpl: 1 }))
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new)
        .and_return(double(dm_payload: { d: 2 }))

      intent = described_class.new(params: params)
      expect(intent).to receive(:post_or_update_message).with({ d: 2 })

      intent.call
    end

    context 'when group scope' do
      let(:params) do
        super().deep_merge(
          metadata: {
            channel_context: {
              scope: 'GROUP',
              conversation_id: 'conv-9',
              channel_type: 'SLACK',
              group_id: 'G1',
              message_id: 'm1'
            }
          }
        ).with_indifferent_access
      end

      it 'stores VA scope switch metadata for group scope' do
        store = instance_double(ServiceBot::VaContextSwitchDataStore, call: true)
        allow(account).to receive(:mee_slack_streaming?).and_return(false)
        allow(ServiceBot::VaContextSwitchDataStore).to receive(:new).with(params: params).and_return(store)
        allow(ServiceBot).to receive(:va_scope_switch_ref_id).with('conv-9').and_return('ref-xyz')
        allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(double(dm_payload: {}))
        allow(ServiceBot::A3CallbackHandlers::Slack::FormFallbackIntent::TemplateParams).to receive(:new)
          .and_return(double(call: {}))
        allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double(call: true))

        expect(store).to receive(:call)

        described_class.new(params: params).call
      end
    end
  end

  describe '#va_scope_switch_ref_id' do
    it 'sets reference_id for group scope without account flags' do
      group_params = params.deep_merge(
        metadata: { channel_context: { scope: 'GROUP', conversation_id: 'conv-9' } }
      )
      allow(ServiceBot).to receive(:va_scope_switch_ref_id).with('conv-9').and_return('ref-123')

      out = described_class.new(params: group_params).send(:va_scope_switch_ref_id)
      expect(out[:reference_id]).to eq('ref-123')
    end

    it 'returns nil reference_id for DM scope' do
      out = described_class.new(params: params).send(:va_scope_switch_ref_id)
      expect(out[:reference_id]).to be_nil
    end
  end

  describe '#template_params' do
    it 'merges context_switch_message onto TemplateParams for DM payloads only' do
      tpl_double = instance_double(ServiceBot::A3CallbackHandlers::Slack::FormFallbackIntent::TemplateParams, call: { item_name: 'Svc' })
      allow(ServiceBot::A3CallbackHandlers::Slack::FormFallbackIntent::TemplateParams).to receive(:new)
        .with(params: params).and_return(tpl_double)

      merged = described_class.new(params: params).send(:template_params)

      expect(merged[:item_name]).to eq('Svc')
      expect(merged[:context_switch_message]).to eq('switch-msg')
    end
  end

  describe '#context_switch_message' do
    it 'delegates to ContextSwitchMessageBuilder' do
      builder = instance_double(ServiceBot::FreddyCallbackHandlers::Slack::ContextSwitchMessageBuilder, call: 'built')
      expect(ServiceBot::FreddyCallbackHandlers::Slack::ContextSwitchMessageBuilder).to receive(:new)
        .with(params: params).and_return(builder)

      expect(described_class.new(params: params).send(:context_switch_message)).to eq('built')
    end
  end
end
