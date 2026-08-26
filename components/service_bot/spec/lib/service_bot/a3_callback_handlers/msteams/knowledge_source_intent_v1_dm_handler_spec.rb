# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Msteams::KnowledgeSourceIntent::V1DmHandler, type: :unit do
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

  let(:knowledge_source_payload) do
    instance_double(
      ServiceBot::Services::A3::KnowledgeSourcePayload,
      payload: { message: '<p>Hello</p>', sources: [] }
    )
  end

  before do
    allow(User).to receive(:current).and_return(instance_double(User, id: 1, name: 'Test User'))
    allow(ServiceBot::Services::A3::KnowledgeSourcePayload).to receive(:new).and_return(knowledge_source_payload)
    allow(ServiceBot::A3::HtmlToPlainText).to receive(:sanitize).with('<p>Hello</p>').and_return('Hello')
  end

  it 'inherits from BaseIntent' do
    expect(described_class.superclass).to eq(ServiceBot::A3CallbackHandlers::BaseIntent)
  end

  describe '#call' do
    it 'posts the V1 a3_msteams_knowledge_source_summary payload via V1 PostMessage' do
      built_payload = { 'channelId' => 1234, 'override' => { 'MS_TEAMS' => {} } }
      payload_factory = instance_double(ServiceBot::Message::PayloadFactory, call: built_payload)

      expect(ServiceBot::Message::PayloadFactory).to receive(:new).with(
        hash_including(
          template: :a3_msteams_knowledge_source_summary,
          values: { summarized_content: 'Hello' },
          to: 'user@example.com'
        )
      ).and_return(payload_factory)

      post_message = instance_double(ServiceBot::Actions::V1::PostMessage, call: true)
      expect(ServiceBot::Actions::V1::PostMessage).to receive(:new).with(payload: built_payload).and_return(post_message)

      described_class.new(params: params).call
    end

    it 'passes nil :to when channel_context omits user_email (line 53)' do
      p = params.deep_dup
      p[:metadata][:channel_context] = p[:metadata][:channel_context].except(:user_email)

      captured_to = nil
      allow(ServiceBot::Message::PayloadFactory).to receive(:new) do |args|
        captured_to = args[:to] if args[:template] == :a3_msteams_knowledge_source_summary
        instance_double(ServiceBot::Message::PayloadFactory, call: {})
      end
      allow(ServiceBot::Actions::V1::PostMessage).to receive(:new).and_return(double(call: true))

      described_class.new(params: p).call

      expect(captured_to).to be_nil
    end

    it 'passes nil :to when metadata channel_context is nil (line 53 channel_context safe-nav)' do
      p = params.deep_dup
      p[:metadata] = { channel_context: nil }

      captured_to = nil
      allow(ServiceBot::Message::PayloadFactory).to receive(:new) do |args|
        captured_to = args[:to]
        instance_double(ServiceBot::Message::PayloadFactory, call: {})
      end

      described_class.new(params: p).send(:payload)

      expect(captured_to).to be_nil
    end

    it 'never routes through the V2 PostMessage action' do
      allow(ServiceBot::Message::PayloadFactory).to receive(:new).and_return(double(call: {}))
      allow(ServiceBot::Actions::V1::PostMessage).to receive(:new).and_return(double(call: true))

      expect(ServiceBot::Actions::PostMessage).not_to receive(:new)

      described_class.new(params: params).call
    end

    it 'passes adapted params with channel_context promoted to root for the PayloadFactory' do
      allow(ServiceBot::Actions::V1::PostMessage).to receive(:new).and_return(double(call: true))

      expect(ServiceBot::Message::PayloadFactory).to receive(:new) do |args|
        expect(args[:params][:channel_context][:channel_unique_id]).to eq('tenant-1')
        expect(args[:params][:channel_context][:user_email]).to eq('user@example.com')
        instance_double(ServiceBot::Message::PayloadFactory, call: {})
      end

      described_class.new(params: params).call
    end
  end

  describe '#summarized_values' do
    it 'returns only summarized_content (sanitized plain_message); no button-block fields' do
      values = described_class.new(params: params).send(:summarized_values)

      expect(values).to eq(summarized_content: 'Hello')
    end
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
            channel_unique_id: 'tenant-1',
            user_email: 'user@example.com',
            fs_request_id: 'fs-2',
            conversation_id: 'conv-scope'
          }
        }
      }.with_indifferent_access
    end

    before do
      allow(ServiceBot::A3::HtmlToPlainText).to receive(:sanitize).with('<p>Hi</p>').and_return('Hi')
      allow(ServiceBot::Services::A3::KnowledgeSourcePayload).to receive(:new).and_return(
        instance_double(ServiceBot::Services::A3::KnowledgeSourcePayload, payload: { message: '<p>Hi</p>', sources: [] })
      )
    end

    # V1 MS Teams accounts intentionally bypass the GROUP→DM context-switch
    # flow — no channel hint, no Redis scope-switch persist, no Freddy event.
    it 'posts ONLY the article-summary DM payload (no context-switch on V1)' do
      allow(ServiceBot::Message::PayloadFactory).to receive(:new).and_return(double(call: {}))

      expect(ServiceBot::Actions::MessagePayloadFactory).not_to receive(:new)
      expect(ServiceBot::VaContextSwitchDataStore).not_to receive(:new)
      expect(ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent).not_to receive(:new)
      expect(ServiceBot::Actions::V1::PostMessage).to receive(:new).once.and_return(double(call: true))

      described_class.new(params: group_params).call
    end
  end

  describe 'private helpers' do
    it 'builds markdown citation text when url is present and returns title when blank' do
      handler = described_class.new(params: params)
      expect(handler.send(:build_url, { title: 'Guide', url: 'https://kb.example.com/g' })).to eq('📖 [Guide](https://kb.example.com/g)')
      expect(handler.send(:build_url, { title: 'Only title', url: '' })).to eq('Only title')
    end
  end

  describe 'targeted line coverage for #payload' do
    it 'passes channel_context user_email as :to to PayloadFactory' do
      built = { 'channelId' => 11 }
      pf = instance_double(ServiceBot::Message::PayloadFactory, call: built)
      expect(ServiceBot::Message::PayloadFactory).to receive(:new).with(
        hash_including(template: :a3_msteams_knowledge_source_summary, to: 'user@example.com')
      ).and_return(pf)
      expect(ServiceBot::Actions::V1::PostMessage).to receive(:new).with(payload: built).and_return(double(call: true))

      described_class.new(params: params).call
    end

    # Branch coverage for v1_dm_handler.rb:24 — `to: channel_context&.dig(:user_email)`
    # safe-nav else-branch when metadata.channel_context is nil. Also exercises
    # `channel_context || {}` else-branch in payload_factory_params.
    it 'passes nil :to and {} channel_context when metadata.channel_context is missing (covers safe-nav else-branch on line 24)' do
      bare = {
        intent_params: {
          messages: [{ message_content: { content: '<p>Hello</p>' }, annotations: [] }]
        }
      }.with_indifferent_access

      built = { 'channelId' => 'nil-cc' }
      pf = instance_double(ServiceBot::Message::PayloadFactory, call: built)
      expect(ServiceBot::Message::PayloadFactory).to receive(:new).with(
        hash_including(
          template: :a3_msteams_knowledge_source_summary,
          to: nil,
          params: hash_including(channel_context: {})
        )
      ).and_return(pf)
      expect(ServiceBot::Actions::V1::PostMessage).to receive(:new).with(payload: built).and_return(double(call: true))

      described_class.new(params: bare).call
    end
  end
end
