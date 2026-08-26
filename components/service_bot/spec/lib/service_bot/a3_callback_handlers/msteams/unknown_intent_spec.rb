# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Msteams::UnknownIntent, type: :unit do
  let(:account) do
    instance_double(
      Account,
      id: 1,
      mee_msteams_streaming?: streaming,
      msteams_v2_account?: msteams_v2,
      va_summarize_enabled?: va_summarize,
      features_included?: false
    )
  end
  let(:streaming) { false }
  let(:msteams_v2) { true }
  let(:va_summarize) { false }
  let(:params) do
    {
      product_ticket_id: 'pt-1',
      intent_params: { messages: [{ message_content: { content: 'x' } }] },
      metadata: {
        channel_context: {
          channel_type: 'ms_teams',
          scope: scope,
          fs_request_id: 'fs-1',
          user_email: 'u@example.com',
          conversation_id: 'conv-1',
          markdown_text: 'help me'
        }
      }
    }.with_indifferent_access
  end
  let(:scope) { 'DM' }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(User).to receive(:current).and_return(instance_double(User, id: 1))
  end

  context 'MS Teams V2 account' do
    let(:msteams_v2) { true }

    it 'posts channel payload in group scope' do
      group_params = params.deep_dup
      group_params[:metadata][:channel_context][:scope] = 'GROUP'
      factory = instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_channel_payload: { kind: :channel })
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(factory)
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: { kind: :channel }).and_return(double(call: true))
      expect(ServiceBot::Actions::V1::PostMessage).not_to receive(:new)

      described_class.new(params: group_params).call
    end

    it 'uses dm payload when streaming is off' do
      factory = instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_dm_payload: { kind: :dm })
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(factory)
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: { kind: :dm }).and_return(double(call: true))

      described_class.new(params: params).call
    end

    it 'uses dm_or_streaming_payload when streaming is on' do
      allow(account).to receive(:mee_msteams_streaming?).and_return(true)
      allow(BaseRedis).to receive(:get_key).and_return('sid-1')
      allow(BaseRedis).to receive(:remove_key)
      factory = instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_streaming_payload: { kind: :stream })
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(factory)
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: { kind: :stream }).and_return(double(call: true))

      described_class.new(params: params).call
    end
  end

  context 'MS Teams V1 account' do
    let(:msteams_v2) { false }

    it 'posts group message via V2 PostMessage (V1/V2 split applies to DM only)' do
      group_params = params.deep_dup
      group_params[:metadata][:channel_context][:scope] = 'GROUP'
      factory = instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_channel_payload: { kind: :channel })
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(factory)
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: { kind: :channel }).and_return(double(call: true))
      expect(ServiceBot::Actions::V1::PostMessage).not_to receive(:new)

      described_class.new(params: group_params).call
    end

    context 'DM scope' do
      it 'uses :default_card and V1::PostMessage when va_summarize_enabled? is false' do
        allow(account).to receive(:va_summarize_enabled?).and_return(false)
        built = { 'channelId' => 1 }
        pf = instance_double(ServiceBot::Message::PayloadFactory, call: built)
        expect(ServiceBot::Message::PayloadFactory).to receive(:new).with(
          template: :default_card,
          to: 'u@example.com',
          values: hash_including(
            show_button: true,
            feedback_meta: hash_including(trace_id: 'pt-1', query_text: 'help me')
          ),
          params: anything
        ).and_return(pf)
        expect(ServiceBot::Actions::V1::PostMessage).to receive(:new).with(payload: built).and_return(double(call: true))
        expect(ServiceBot::Actions::PostMessage).not_to receive(:new)

        described_class.new(params: params).call
      end

      it 'uses :simple_message_text and V1::PostMessage when va_summarize_enabled? is true' do
        allow(account).to receive(:va_summarize_enabled?).and_return(true)
        built = { 'channelId' => 2 }
        pf = instance_double(ServiceBot::Message::PayloadFactory, call: built)
        expect(ServiceBot::Message::PayloadFactory).to receive(:new).with(
          template: :simple_message_text,
          to: 'u@example.com',
          values: hash_including(:message),
          params: anything
        ).and_return(pf)
        expect(ServiceBot::Actions::V1::PostMessage).to receive(:new).with(payload: built).and_return(double(call: true))

        described_class.new(params: params).call
      end

      it 'passes nil :to when user_email is absent from channel_context (line 42)' do
        allow(account).to receive(:va_summarize_enabled?).and_return(true)
        p = params.deep_dup
        p[:metadata][:channel_context] = p[:metadata][:channel_context].except(:user_email)

        captured_to = nil
        pf = instance_double(ServiceBot::Message::PayloadFactory, call: {})
        allow(ServiceBot::Message::PayloadFactory).to receive(:new) do |kwargs|
          captured_to = kwargs[:to]
          pf
        end
        allow(ServiceBot::Actions::V1::PostMessage).to receive(:new).and_return(double(call: true))

        described_class.new(params: p).call
        expect(captured_to).to be_nil
      end

      it 'passes nil :to when channel_context is nil (&. receiver else branch on line 42)' do
        allow(account).to receive(:va_summarize_enabled?).and_return(true)

        captured_to = nil
        pf = instance_double(ServiceBot::Message::PayloadFactory, call: {})
        allow(ServiceBot::Message::PayloadFactory).to receive(:new) do |kwargs|
          captured_to = kwargs[:to]
          pf
        end
        allow(ServiceBot::Actions::V1::PostMessage).to receive(:new).and_return(double(call: true))

        handler = described_class.new(params: params)
        allow(handler).to receive(:channel_context).and_return(nil)
        handler.call

        expect(captured_to).to be_nil
      end

      it 'uses fs_request_id as trace in feedback_meta when product_ticket_id is blank (line 76)' do
        allow(account).to receive(:va_summarize_enabled?).and_return(false)
        p = params.except(:product_ticket_id)

        captured_meta = nil
        pf = instance_double(ServiceBot::Message::PayloadFactory, call: {})
        allow(ServiceBot::Message::PayloadFactory).to receive(:new) do |kwargs|
          captured_meta = kwargs[:values][:feedback_meta]
          pf
        end
        allow(ServiceBot::Actions::V1::PostMessage).to receive(:new).and_return(double(call: true))

        described_class.new(params: p).call
        expect(captured_meta[:trace_id]).to eq('fs-1')
      end

      it 'uses conversation_id as trace when product_ticket_id and fs_request_id are absent (lines 75-77)' do
        allow(account).to receive(:va_summarize_enabled?).and_return(false)
        p = params.except(:product_ticket_id).deep_dup
        p[:metadata][:channel_context] = p[:metadata][:channel_context].except(:fs_request_id)

        captured_meta = nil
        pf = instance_double(ServiceBot::Message::PayloadFactory, call: {})
        allow(ServiceBot::Message::PayloadFactory).to receive(:new) do |kwargs|
          captured_meta = kwargs[:values][:feedback_meta]
          pf
        end
        allow(ServiceBot::Actions::V1::PostMessage).to receive(:new).and_return(double(call: true))

        described_class.new(params: p).call
        expect(captured_meta[:trace_id]).to eq('conv-1')
      end

      it 'uses cant_find_anything copy for query_text when markdown_text is absent (line 81)' do
        allow(account).to receive(:va_summarize_enabled?).and_return(false)
        p = params.deep_dup
        p[:metadata][:channel_context] = p[:metadata][:channel_context].except(:markdown_text)

        captured_meta = nil
        pf = instance_double(ServiceBot::Message::PayloadFactory, call: {})
        allow(ServiceBot::Message::PayloadFactory).to receive(:new) do |kwargs|
          captured_meta = kwargs[:values][:feedback_meta]
          pf
        end
        allow(ServiceBot::Actions::V1::PostMessage).to receive(:new).and_return(double(call: true))

        described_class.new(params: p).call
        expect(captured_meta[:query_text]).to eq(I18n.t('answer_bot.templates.cant_find_anything'))
      end

      it 'uses messages fallback for v1_feedback_query_text when channel_context is nil (line 81 &. else)' do
        allow(account).to receive(:va_summarize_enabled?).and_return(false)
        handler = described_class.new(params: params)
        allow(handler).to receive(:channel_context).and_return(nil)

        expect(handler.send(:v1_feedback_query_text)).to eq(I18n.t('answer_bot.templates.cant_find_anything'))
      end

      it 'falls through v1_trace_id when channel_context is nil and product_ticket_id is blank (lines 75–77)' do
        allow(account).to receive(:va_summarize_enabled?).and_return(false)
        sparse = params.except(:product_ticket_id).deep_dup
        handler = described_class.new(params: sparse)
        allow(handler).to receive(:channel_context).and_return(nil)
        allow(handler).to receive(:conversation_id).and_return(nil)

        expect(handler.send(:v1_trace_id)).to eq('')
      end

      it 'passes nil :to when metadata.channel_context is absent (covers line 42)' do
        allow(account).to receive(:va_summarize_enabled?).and_return(true)
        bare_params = { product_ticket_id: 'pt-1', intent_params: { messages: [{ message_content: { content: 'x' } }] }, metadata: {} }.with_indifferent_access

        built = { 'channelId' => 9 }
        pf = instance_double(ServiceBot::Message::PayloadFactory, call: built)
        expect(ServiceBot::Message::PayloadFactory).to receive(:new).with(
          hash_including(template: :simple_message_text, to: nil)
        ).and_return(pf)
        allow(ServiceBot::Actions::V1::PostMessage).to receive(:new).and_return(double(call: true))

        described_class.new(params: bare_params).call
      end

      # Coverage: unknown_intent.rb line 76 — `channel_context&.dig(:fs_request_id).presence ||`.
      # When product_ticket_id is blank, v1_trace_id falls through to fs_request_id from channel_context.
      it 'falls back to channel_context fs_request_id for trace_id when product_ticket_id is blank (covers line 76)' do
        allow(account).to receive(:va_summarize_enabled?).and_return(false)
        p = params.deep_dup
        p[:product_ticket_id] = ''
        p[:metadata][:channel_context][:fs_request_id] = 'fs-fallback-1'

        built = { 'channelId' => 10 }
        pf = instance_double(ServiceBot::Message::PayloadFactory, call: built)
        expect(ServiceBot::Message::PayloadFactory).to receive(:new).with(
          hash_including(
            template: :default_card,
            values: hash_including(feedback_meta: hash_including(trace_id: 'fs-fallback-1'))
          )
        ).and_return(pf)
        allow(ServiceBot::Actions::V1::PostMessage).to receive(:new).and_return(double(call: true))

        described_class.new(params: p).call
      end

      # Coverage: unknown_intent.rb line 76 — third branch.
      # Falls through to conversation_id.to_s when both product_ticket_id and fs_request_id are blank.
      it 'falls back to conversation_id for trace_id when product_ticket_id and fs_request_id are blank (covers line 76)' do
        allow(account).to receive(:va_summarize_enabled?).and_return(false)
        p = params.deep_dup
        p[:product_ticket_id] = ''
        p[:metadata][:channel_context].delete(:fs_request_id)
        p[:metadata][:channel_context][:conversation_id] = 'conv-trace-2'

        built = { 'channelId' => 11 }
        pf = instance_double(ServiceBot::Message::PayloadFactory, call: built)
        expect(ServiceBot::Message::PayloadFactory).to receive(:new).with(
          hash_including(
            template: :default_card,
            values: hash_including(feedback_meta: hash_including(trace_id: 'conv-trace-2'))
          )
        ).and_return(pf)
        allow(ServiceBot::Actions::V1::PostMessage).to receive(:new).and_return(double(call: true))

        described_class.new(params: p).call
      end

      # Coverage: unknown_intent.rb line 81 — `channel_context&.dig(:markdown_text).presence || messages`.
      # Falls back to the cant_find_anything message when markdown_text is blank.
      it 'falls back to cant_find_anything message for query_text when markdown_text is blank (covers line 81)' do
        allow(account).to receive(:va_summarize_enabled?).and_return(false)
        p = params.deep_dup
        p[:metadata][:channel_context].delete(:markdown_text)
        expected_msg = I18n.t('answer_bot.templates.cant_find_anything')

        built = { 'channelId' => 12 }
        pf = instance_double(ServiceBot::Message::PayloadFactory, call: built)
        expect(ServiceBot::Message::PayloadFactory).to receive(:new).with(
          hash_including(
            template: :default_card,
            values: hash_including(feedback_meta: hash_including(query_text: expected_msg))
          )
        ).and_return(pf)
        allow(ServiceBot::Actions::V1::PostMessage).to receive(:new).and_return(double(call: true))

        described_class.new(params: p).call
      end

      it 'falls back through nil channel_context for both trace_id and query_text (covers safe-nav else-branches on lines 76 and 81)' do
        allow(account).to receive(:va_summarize_enabled?).and_return(false)
        bare = {
          product_ticket_id: '',
          intent_params: { messages: [{ message_content: { content: 'x' } }] },
          metadata: {}
        }.with_indifferent_access
        expected_msg = I18n.t('answer_bot.templates.cant_find_anything')

        built = { 'channelId' => 13 }
        pf = instance_double(ServiceBot::Message::PayloadFactory, call: built)
        expect(ServiceBot::Message::PayloadFactory).to receive(:new).with(
          hash_including(
            template: :default_card,
            to: nil,
            values: hash_including(
              feedback_meta: hash_including(trace_id: '', query_text: expected_msg)
            )
          )
        ).and_return(pf)
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: built).and_return(double(call: true))

        described_class.new(params: bare).call
      end
    end
  end
end
