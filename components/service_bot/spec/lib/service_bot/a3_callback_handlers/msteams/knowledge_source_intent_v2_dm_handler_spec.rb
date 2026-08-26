# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Msteams::KnowledgeSourceIntent::V2DmHandler, type: :unit do
  let(:params) do
    {
      intent_params: {
        messages: [
          {
            message_content: { content: '<p>Hello</p>' },
            annotations: []
          }
        ]
      },
      metadata: {
        channel_context: {
          channel_type: 'ms_teams',
          scope: 'DM',
          user_email: 'user@example.com',
          channel_unique_id: 'tenant-1',
          fs_request_id: 'fs-req-1'
        }
      }
    }.with_indifferent_access
  end

  before do
    allow(User).to receive(:current).and_return(instance_double(User, id: 1, name: 'Test User'))
    allow(ServiceBot).to receive(:prevent_unfurl).and_return({ unfurl: false })
    allow(ServiceBot::Services::A3::KnowledgeSourcePayload).to receive(:new).and_return(
      instance_double(ServiceBot::Services::A3::KnowledgeSourcePayload, payload: { message: 'm', sources: [] })
    )
    # Skip "see results in app" channel hint so #call emits a single PostMessage (knowledge DM only).
    allow(Account.current).to receive(:conversational_support_in_msteams_channel?).and_return(true)
    allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)
  end

  it 'inherits from BaseIntent' do
    expect(described_class.superclass).to eq(ServiceBot::A3CallbackHandlers::BaseIntent)
  end

  describe '#call' do
    it 'uses teams_streaming_payload for knowledge DM when MS Teams streaming is on and a stream entity id exists' do
      allow(Account.current).to receive(:mee_msteams_streaming?).and_return(true)
      allow(SlackBlockKitBuilder).to receive(:render).and_return({ 'type' => 'AdaptiveCard', 'version' => '1.4' })
      allow(BaseRedis).to receive(:get_key).and_return('stream-entity-1')
      allow(BaseRedis).to receive(:remove_key)

      captured_payloads = []
      allow(ServiceBot::Actions::PostMessage).to receive(:new) do |args|
        captured_payloads << args[:payload].with_indifferent_access
        double(call: true)
      end

      described_class.new(params: params).call

      last = captured_payloads.last
      expect(last[:reference_id]).to eq('fs-req-1')

      ms_teams_block = last.dig(:body, 'MS_TEAMS') || last.dig(:body, :MS_TEAMS) || last.dig('body', 'MS_TEAMS')
      expect(ms_teams_block.with_indifferent_access['entity_type']).to eq('STREAM_ENTITY')
    end

    it 'uses teams_dm_payload for knowledge DM when streaming is off' do
      allow(Account.current).to receive(:mee_msteams_streaming?).and_return(false)

      captured_payloads = []
      allow(ServiceBot::Actions::PostMessage).to receive(:new) do |args|
        captured_payloads << args[:payload].with_indifferent_access
        double(call: true)
      end

      described_class.new(params: params).call

      last = captured_payloads.last
      expect(last[:reference_id]).to be_nil
      expect(last.dig(:body, 'MS_TEAMS', :entity_type)).to be_nil
    end

    it 'never routes through the V1 PostMessage action' do
      allow(Account.current).to receive(:mee_msteams_streaming?).and_return(false)
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double(call: true))

      expect(ServiceBot::Actions::V1::PostMessage).not_to receive(:new)

      described_class.new(params: params).call
    end

    context 'when channel scope is GROUP (knowledge DM handler still runs for sensitive routing)' do
      let(:group_params) do
        {
          product_ticket_id: 'grp-ticket-1',
          intent_params: {
            messages: [
              { message_content: { content: '<p>Hi</p>' }, annotations: [] }
            ]
          },
          metadata: {
            channel_context: {
              channel_type: 'ms_teams',
              scope: 'GROUP',
              fs_request_id: 'fs-2',
              conversation_id: 'conv-scope'
            }
          }
        }.with_indifferent_access
      end

      it 'calls VaContextSwitchDataStore from set_va_scope_switch_metadata_in_redis when group scope' do
        store = instance_double(ServiceBot::VaContextSwitchDataStore, call: true)
        allow(ServiceBot::VaContextSwitchDataStore).to receive(:new).with(params: group_params).and_return(store)

        described_class.new(params: group_params).send(:set_va_scope_switch_metadata_in_redis)

        expect(store).to have_received(:call)
      end

      it 'returns scope-switch ref id from ServiceBot when group scope' do
        allow(ServiceBot).to receive(:va_scope_switch_ref_id).with('conv-scope').and_return('ref-from-svc')

        ref = described_class.new(params: group_params).send(:va_scope_switch_ref_id)

        expect(ref).to eq(reference_id: 'ref-from-svc')
      end

      it 'posts channel redirect, see-results hint when summarize is off, then DM knowledge payload' do
        allow(Account.current).to receive(:va_summarize_enabled?).and_return(false)
        allow(Account.current).to receive(:mee_msteams_streaming?).and_return(false)
        allow(ServiceBot::FreddyCallbackHandlers::Msteams::DeepLinkUrlHelper).to receive(:message_tab_url).and_return('https://teams.example/tab')

        expect(ServiceBot::Actions::PostMessage).to receive(:new).at_least(2).times.and_return(double(call: true))

        described_class.new(params: group_params).call
      end

      it 'uses the conversational-support DM copy for the redirect card' do
        allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)
        allow(Account.current).to receive(:conversational_support_in_msteams_channel?).and_return(true)
        allow(Account.current).to receive(:mee_msteams_streaming?).and_return(false)
        allow(ServiceBot::FreddyCallbackHandlers::Msteams::DeepLinkUrlHelper).to receive(:message_tab_url).and_return('https://teams.example/tab')

        allow(I18n).to receive(:t).with('answer_bot.templates.teams_default_context_switch_message', anything).and_return('ctx switch')
        expect(I18n).to receive(:t).with('answer_bot.templates.access_control_check_dm_msg').and_return('check dm copy')
        expect(ServiceBot::Actions::PostMessage).to receive(:new).at_least(:twice).and_return(double(call: true))

        described_class.new(params: group_params).call
      end
    end
  end

  describe 'group scope branches' do
    let(:group_params) do
      {
        product_ticket_id: 'grp-ticket-1',
        intent_params: {
          messages: [
            { message_content: { content: '<p>Hi</p>' }, annotations: [] }
          ]
        },
        metadata: {
          channel_context: {
            channel_type: 'ms_teams',
            scope: 'GROUP',
            fs_request_id: 'fs-2',
            conversation_id: 'conv-scope'
          }
        }
      }.with_indifferent_access
    end

    it 'does not persist scope switch when DM scope' do
      expect(ServiceBot::VaContextSwitchDataStore).not_to receive(:new)

      described_class.new(params: params).send(:set_va_scope_switch_metadata_in_redis)
    end

    it 'returns nil reference_id from va_scope_switch_ref_id when DM scope' do
      expect(described_class.new(params: params).send(:va_scope_switch_ref_id)).to eq(reference_id: nil)
    end

    it 'merges context_switch_message into template_params for GROUP scope' do
      allow(Account.current).to receive(:mee_msteams_streaming?).and_return(false)
      allow(ServiceBot::FreddyCallbackHandlers::Msteams::ContextSwitchMessageBuilder).to receive(:new)
        .with(params: group_params)
        .and_return(instance_double(ServiceBot::FreddyCallbackHandlers::Msteams::ContextSwitchMessageBuilder, call: 'switch-copy'))

      base = { articles: [] }
      handler = described_class.new(params: group_params)
      allow(handler).to receive(:knowledge_source_template_params).and_return(base)

      out = handler.send(:template_params)

      expect(out[:context_switch_message]).to eq('switch-copy')
    end

    it 'does not add context_switch_message for DM scope (ternary false branch)' do
      handler = described_class.new(params: params)
      allow(handler).to receive(:knowledge_source_template_params).and_return({ articles: [] })

      expect(handler.send(:template_params)).to eq({ articles: [] })
    end
  end

  describe 'private helpers' do
    it 'builds markdown citation text when url is present and returns title when blank' do
      handler = described_class.new(params: params)
      expect(handler.send(:build_url, { title: 'Guide', url: 'https://kb.example.com/g' })).to eq('📖 [Guide](https://kb.example.com/g)')
      expect(handler.send(:build_url, { title: 'Only title', url: '' })).to eq('Only title')
    end
  end
end
