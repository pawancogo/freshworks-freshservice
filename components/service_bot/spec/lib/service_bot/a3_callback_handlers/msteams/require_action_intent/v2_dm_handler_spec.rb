# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Msteams::RequireActionIntent::V2DmHandler, type: :unit do
  before_all do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  def params(scope: 'DM')
    conversation_id = '9c5b78ac-ccc6-48cc-808e-2b3915fb199d'
    {
      'product': 'freshservice',
      'account_id': '1',
      'group_id': '3635',
      'query_text': 'i need adobe access',
      'conversation_id': conversation_id,
      'product_ticket_id': conversation_id,
      'message_id': 'e7e62c79-bbbf-464f-9905-2ab2672e3eb5',
      'channel_type': 'chat',
      'channel_product': 'ms_teams',
      'channel_context': {
        'user_email': 'sample@freshservice.com',
        'account_id': 1,
        'fs_request_id': 'cf76327b-2992-4d87-8af5-383ef3c72786',
        'user_id': 47270,
        'event_type': 'message_received',
        'scope': scope,
        'group_parent_id': '5946',
        'group_id': '7839866231326734264',
        'channel_type': 'MS_TEAMS',
        'channel_id': 7839866231326612000
      },
      'metadata': {
        'channel_context': {
          'scope': scope,
          'channel_type': 'ms_teams',
          'conversation_id': conversation_id,
          'group_id': '7839866231326734264'
        }
      },
      'intent_params': {
        'messages': [
          { 'message_content': { 'content': 'placeholder' }, 'annotations': [] }
        ]
      },
      'responses': [
        {
          'message_text': "I have found these services items from my library. Please select one to proceed. \n1 - Adobe Photoshop CS6\n2 - Adobe Premiere Pro CC\n3 - Adobe indesign\n4 - Adobe Illustrator CC"
        }
      ]
    }.with_indifferent_access
  end

  it 'inherits from BaseIntent' do
    expect(described_class.superclass).to eq(ServiceBot::A3CallbackHandlers::BaseIntent)
  end

  describe '#call' do
    context 'when scope is GROUP' do
      before do
        @agent.make_current
        allow(SlackBlockKitBuilder).to receive(:render).and_return(
          { 'type' => 'ADAPTIVE_CARD', 'version' => '1.4', 'body' => [] }
        )
      end

      it 'posts both the channel hint and the multiturn DM message via V2 PostMessage' do
        @agent.make_current
        allow(Account.current).to receive(:mee_msteams_streaming?).and_return(false)
        allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {}))
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).twice.and_return(double('PostMessage', call: 'success'))
        expect(ServiceBot::FreddyCallbackHandlers::Msteams::ContextSwitchMessageBuilder).to receive(:new).with(params: params(scope: 'GROUP')).and_return(double('ContextSwitchMessageBuilder', call: 'success'))

        described_class.new(params: params(scope: 'GROUP')).call
      end

      it 'never routes through V1 PostMessage' do
        @agent.make_current
        allow(Account.current).to receive(:mee_msteams_streaming?).and_return(false)
        allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {}))
        allow(ServiceBot::FreddyCallbackHandlers::Msteams::ContextSwitchMessageBuilder).to receive(:new).and_return(
          double('ContextSwitchMessageBuilder', call: 'ctx-msg')
        )
        allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double('PostMessage', call: 'success'))

        expect(ServiceBot::Actions::V1::PostMessage).not_to receive(:new)

        described_class.new(params: params(scope: 'GROUP')).call
      end

      it 'builds the expected multiturn DM payload' do
        @agent.make_current
        allow(Account.current).to receive(:mee_msteams_streaming?).and_return(false)
        allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {}))

        handler = described_class.new(params: params(scope: 'GROUP'))
        payload = handler.send(:payload)

        expect(payload).to include(realm: 'ms_teams', user_email: 'sample@freshservice.com', act_as: 'bot')
        ms_teams = payload.dig(:body, 'MS_TEAMS') || payload.dig(:body, :MS_TEAMS)
        expect(ms_teams).to be_a(Hash)
        handler.call
      end

      it 'does not post Freddy context-switch events' do
        allow(Account.current).to receive(:mee_msteams_streaming?).and_return(false)
        allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {}))
        allow(ServiceBot::FreddyCallbackHandlers::Msteams::ContextSwitchMessageBuilder).to receive(:new)
          .and_return(double(call: 'ctx'))
        allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double(call: 'success'))

        expect(ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent).not_to receive(:new)

        described_class.new(params: params(scope: 'GROUP')).call
      end

      it 'stores VA scope-switch metadata for group scope' do
        store = instance_double(ServiceBot::VaContextSwitchDataStore, call: true)
        allow(ServiceBot::VaContextSwitchDataStore).to receive(:new).with(params: params(scope: 'GROUP')).and_return(store)
        allow(Account.current).to receive(:mee_msteams_streaming?).and_return(false)
        allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {}))
        allow(ServiceBot::FreddyCallbackHandlers::Msteams::ContextSwitchMessageBuilder).to receive(:new)
          .and_return(double(call: 'ctx'))
        allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double(call: 'success'))

        described_class.new(params: params(scope: 'GROUP')).call

        expect(store).to have_received(:call)
      end
    end

    context 'when scope is DM' do
      it 'posts the multiturn DM message via V2 PostMessage' do
        allow(Account.current).to receive(:mee_msteams_streaming?).and_return(false)
        allow(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {}))
        allow(SlackBlockKitBuilder).to receive(:render).and_return(
          { 'type' => 'ADAPTIVE_CARD', 'version' => '1.4', 'card_info' => { 'type' => 'AdaptiveCard', 'body' => [] } }
        )

        expect(ServiceBot::Actions::PostMessage).to receive(:new) do |args|
          expect(args[:payload]).to include(realm: 'ms_teams', is_markdown: true, user_email: 'sample@freshservice.com', act_as: 'bot')
          expect(args[:payload][:body]).to be_a(Hash)
        end.and_return(double('PostMessage', call: 'success'))

        described_class.new(params: params).call
      end
    end
  end

  describe '#payload' do
    let(:base_params) { { channel_context: { fs_request_id: 'abc-123' }, responses: [{ message_text: 'x' }] }.with_indifferent_access }
    subject(:handler) { described_class.new(params: base_params) }

    before do
      allow(handler).to receive(:message).and_return('some_value')
      allow(handler).to receive(:context_switch_message).and_return('context_switch_message')
    end

    context 'when mee_msteams_streaming? is true' do
      before do
        allow(Account.current).to receive(:mee_msteams_streaming?).and_return(true)
        allow(handler).to receive(:dm_or_streaming_payload).and_return(:streaming_payload_result)
      end

      it 'calls dm_or_streaming_payload and returns its result' do
        expect(handler.send(:payload)).to eq(:streaming_payload_result)
      end
    end

    context 'when mee_msteams_streaming? is false' do
      before do
        allow(Account.current).to receive(:mee_msteams_streaming?).and_return(false)
        allow_any_instance_of(ServiceBot::Actions::MessagePayloadFactory).to receive(:teams_dm_payload).and_return(:dm_payload_result)
      end

      it 'builds and returns teams_dm_payload from MessagePayloadFactory' do
        expect(handler.send(:payload)).to eq(:dm_payload_result)
      end
    end
  end

  describe '#va_scope_switch_ref_id' do
    before { @agent.make_current }

    it 'sets reference_id from ServiceBot.va_scope_switch_ref_id when group scope' do
      group_params = params(scope: 'GROUP')
      conversation_id = group_params.dig(:metadata, :channel_context, :conversation_id)
      allow(ServiceBot).to receive(:va_scope_switch_ref_id).with(conversation_id).and_return('va-scope-ref')

      h = described_class.new(params: group_params)
      expect(h.send(:va_scope_switch_ref_id)).to eq(reference_id: 'va-scope-ref')
    end

    it 'returns nil reference_id when scope is DM' do
      h = described_class.new(params: params(scope: 'DM'))
      expect(h.send(:va_scope_switch_ref_id)).to eq(reference_id: nil)
    end
  end
end
