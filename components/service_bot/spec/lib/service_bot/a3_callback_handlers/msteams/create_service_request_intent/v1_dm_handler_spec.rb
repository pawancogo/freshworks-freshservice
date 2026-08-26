# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Msteams::CreateServiceRequestIntent::V1DmHandler, type: :unit do
  let(:user) { instance_double(User) }
  let(:account) { instance_double(Account, id: 9_001) }

  let(:params) do
    {
      product_ticket_id: 'pt-1',
      channel_context: {
        user_email: 'agent@example.com',
        channel_type: 'ms_teams',
        channel_unique_id: 'cu-1',
        scope: 'DM'
      },
      metadata: {
        channel_context: {
          user_email: 'agent@example.com',
          channel_type: 'ms_teams',
          channel_unique_id: 'cu-1',
          scope: 'DM',
          conversation_id: 'conv-1',
          markdown_text: '**note**'
        }
      },
      intent_params: {
        messages: [
          { message_content: { content: '<p>Created</p>' }, annotations: [] }
        ]
      }
    }.with_indifferent_access
  end

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(User).to receive(:current).and_return(user)
    allow(ServiceBot::A3::HtmlToPlainText).to receive(:sanitize).and_return('Created')
  end

  it 'inherits directly from BaseIntent (no shared Dm base)' do
    expect(described_class.superclass).to eq(ServiceBot::A3CallbackHandlers::BaseIntent)
  end

  describe '#payload' do
    it 'sets PayloadFactory :to from channel_context user_email (line 18)' do
      built = {}
      pf = instance_double(ServiceBot::Message::PayloadFactory, call: built)
      handler = described_class.new(params: params)
      expect(ServiceBot::Message::PayloadFactory).to receive(:new).with(
        hash_including(
          to: 'agent@example.com',
          template: :simple_message_text,
          values: { message: 'Created', show_button: false },
          params: handler.send(:payload_factory_params)
        )
      ).and_return(pf)

      expect(handler.send(:payload)).to eq(built)
    end

    it 'sets :to to nil when metadata channel_context has no user_email' do
      p = params.deep_dup
      p[:metadata][:channel_context] = p[:metadata][:channel_context].except(:user_email, 'user_email')
      pf = instance_double(ServiceBot::Message::PayloadFactory, call: {})
      expect(ServiceBot::Message::PayloadFactory).to receive(:new).with(hash_including(to: nil)).and_return(pf)

      described_class.new(params: p).send(:payload)
    end

    it 'sets :to nil and passes payload_factory_params when metadata.channel_context is absent (nil&.dig branch)' do
      p = params.deep_dup
      p[:metadata] = {}
      handler = described_class.new(params: p)
      pf = instance_double(ServiceBot::Message::PayloadFactory, call: {})

      expect(ServiceBot::Message::PayloadFactory).to receive(:new) do |kwargs|
        expect(kwargs[:to]).to be_nil
        expect(kwargs[:template]).to eq(:simple_message_text)
        expect(kwargs[:values]).to eq(message: 'Created', show_button: false)
        expect(kwargs[:params][:channel_context]).to eq({})
        expect(kwargs[:params][:product_ticket_id]).to eq('pt-1')
        pf
      end

      handler.send(:payload)
    end

    it 'passes :to and :params keywords exactly as channel_context&.dig and payload_factory_params ' do
      handler = described_class.new(params: params)
      merged = handler.send(:payload_factory_params)
      pf = instance_double(ServiceBot::Message::PayloadFactory, call: {})

      expect(ServiceBot::Message::PayloadFactory).to receive(:new) do |kwargs|
        expect(kwargs[:to]).to eq(handler.send(:channel_context)&.dig(:user_email))
        expect(kwargs[:params]).to eq(merged)
        pf
      end

      handler.send(:payload)
    end
  end

  describe '#call' do
    it 'posts the V1 :simple_message_text card via V1::PostMessage with channel_context user_email' do
      built = { 'channelId' => 1 }
      pf = instance_double(ServiceBot::Message::PayloadFactory, call: built)

      expect(ServiceBot::Message::PayloadFactory).to receive(:new).with(
        hash_including(
          template: :simple_message_text,
          values: { message: 'Created', show_button: false },
          to: 'agent@example.com'
        )
      ).and_return(pf)

      expect(ServiceBot::Actions::V1::PostMessage).to receive(:new).with(payload: built).and_return(double(call: true))
      expect(ServiceBot::Actions::PostMessage).not_to receive(:new)

      described_class.new(params: params).call
    end

    it 'never delegates to ConfirmationMessagePrivateHandler (no Freddy context-switch)' do
      allow(ServiceBot::Message::PayloadFactory).to receive(:new).and_return(double(call: {}))
      allow(ServiceBot::Actions::V1::PostMessage).to receive(:new).and_return(double(call: true))

      expect(ServiceBot::FreddyCallbackHandlers::Msteams::CreateServiceRequest::ConfirmationMessagePrivateHandler).not_to receive(:new)

      described_class.new(params: params).call
    end

    it 'promotes metadata.channel_context onto :params for the PayloadFactory adapter shape' do
      allow(ServiceBot::Actions::V1::PostMessage).to receive(:new).and_return(double(call: true))

      expect(ServiceBot::Message::PayloadFactory).to receive(:new) do |kwargs|
        expect(kwargs[:params][:channel_context][:user_email]).to eq('agent@example.com')
        expect(kwargs[:params][:channel_context][:channel_unique_id]).to eq('cu-1')
        instance_double(ServiceBot::Message::PayloadFactory, call: {})
      end

      described_class.new(params: params).call
    end

    # Branch coverage for v1_dm_handler.rb:18 — `to: channel_context&.dig(:user_email)`.
    # When metadata.channel_context is nil, the safe-nav `&.` else-branch is taken
    # and :to is passed as nil; payload_factory_params then falls back to {} via `|| {}`.
    it 'passes nil :to and falls back to {} for channel_context when metadata.channel_context is missing (covers safe-nav else-branch on line 18)' do
      bare = {
        product_ticket_id: 'pt-1',
        intent_params: { messages: [{ message_content: { content: '<p>Created</p>' }, annotations: [] }] }
      }.with_indifferent_access

      built = { 'channelId' => 'nil-cc' }
      pf = instance_double(ServiceBot::Message::PayloadFactory, call: built)
      expect(ServiceBot::Message::PayloadFactory).to receive(:new).with(
        hash_including(
          template: :simple_message_text,
          to: nil,
          params: hash_including(channel_context: {})
        )
      ).and_return(pf)
      expect(ServiceBot::Actions::V1::PostMessage).to receive(:new).with(payload: built).and_return(double(call: true))

      described_class.new(params: bare).call
    end
  end
end
