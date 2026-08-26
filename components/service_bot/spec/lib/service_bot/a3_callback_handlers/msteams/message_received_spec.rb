# frozen_string_literal: true

require 'rails_helper'
require_relative '../portal/form_fallback_params_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Msteams::MessageReceived, type: :unit do
  include ServiceBot::A3CallbackHandlers::Portal::FormFallbackParamsHelper

  before do
    allow(VirtualAgent::Metrics).to receive(:new).and_return(instance_double(VirtualAgent::Metrics, call: true))
  end

  def expected_routed_params(params)
    p = params.respond_to?(:to_unsafe_h) ? params.to_unsafe_h : params
    p = p.with_indifferent_access
    cc = p.dig(:metadata, :channel_context)
    p.merge(channel_context: cc)
  end

  def message_received_params(intent: 'MESSAGE')
    {
      intent: intent,
      product_ticket_id: '42',
      product_user_id: 1,
      intent_params: {
        messages: [{ type: 'text', message_content: { content: 'Hello' } }]
      },
      metadata: {
        channel_context: {
          channel_type: 'ms_teams',
          scope: 'DM',
          event_type: 'message_received',
          user_email: 'user@example.com',
          channel_unique_id: 'tenant-1',
          request_id: 'req-1',
          fs_request_id: 'fs-1'
        }
      }
    }.with_indifferent_access
  end

  describe '#intent_type and #metrics_params' do
    it 'exposes intent and metrics merge for VirtualAgent::Metrics' do
      params = message_received_params(intent: 'FEEDBACK')
      inst = described_class.new(params: params)
      expect(inst.send(:intent_type)).to eq('FEEDBACK')
      merged = inst.send(:metrics_params)
      expect(merged[:user_id]).to eq(1)
      expect(merged[:channel_context]).to be_a(Hash)
    end
  end

  describe '#call' do
    it 'routes MESSAGE intent to Msteams::MessageIntent' do
      params = message_received_params(intent: 'MESSAGE')
      handler = instance_double(ServiceBot::A3CallbackHandlers::Msteams::MessageIntent, call: true)
      expect(ServiceBot::A3CallbackHandlers::Msteams::MessageIntent).to receive(:new).with(params: expected_routed_params(params)).and_return(handler)
      expect(handler).to receive(:call)

      described_class.new(params: params).call
    end

    it 'routes FORM_FALLBACK intent to Msteams::FormFallbackIntent' do
      params = partial_form_fallback_params(catalog_id: 1).deep_merge(
        metadata: {
          channel_context: {
            channel_type: 'ms_teams',
            scope: 'DM',
            user_email: 'u@example.com',
            channel_unique_id: 't1'
          }
        }
      )
      handler = instance_double(ServiceBot::A3CallbackHandlers::Msteams::FormFallbackIntent, call: true)
      expect(ServiceBot::A3CallbackHandlers::Msteams::FormFallbackIntent).to receive(:new).with(params: expected_routed_params(params)).and_return(handler)
      expect(handler).to receive(:call)

      described_class.new(params: params).call
    end

    it 'routes FEEDBACK intent to Msteams::FeedbackIntent' do
      params = message_received_params(intent: 'FEEDBACK')
      handler = instance_double(ServiceBot::A3CallbackHandlers::Msteams::FeedbackIntent, call: true)
      expect(ServiceBot::A3CallbackHandlers::Msteams::FeedbackIntent).to receive(:new).with(params: expected_routed_params(params)).and_return(handler)
      expect(handler).to receive(:call)

      described_class.new(params: params).call
    end

    it 'routes CREATE_SERVICE_REQUEST intent to Msteams::CreateServiceRequestIntent' do
      params = message_received_params(intent: 'CREATE_SERVICE_REQUEST')
      handler = instance_double(ServiceBot::A3CallbackHandlers::Msteams::CreateServiceRequestIntent, call: true)
      expect(ServiceBot::A3CallbackHandlers::Msteams::CreateServiceRequestIntent).to receive(:new).with(params: expected_routed_params(params)).and_return(handler)
      expect(handler).to receive(:call)

      described_class.new(params: params).call
    end

    it 'routes UNKNOWN intent to Msteams::UnknownIntent' do
      params = message_received_params(intent: 'UNKNOWN')
      handler = instance_double(ServiceBot::A3CallbackHandlers::Msteams::UnknownIntent, call: true)
      expect(ServiceBot::A3CallbackHandlers::Msteams::UnknownIntent).to receive(:new).with(params: expected_routed_params(params)).and_return(handler)
      expect(handler).to receive(:call)

      described_class.new(params: params).call
    end

    it 'defaults to MessageIntent for unregistered intent' do
      params = message_received_params(intent: 'SOME_OTHER')
      handler = instance_double(ServiceBot::A3CallbackHandlers::Msteams::MessageIntent, call: true)
      expect(ServiceBot::A3CallbackHandlers::Msteams::MessageIntent).to receive(:new).with(params: expected_routed_params(params)).and_return(handler)
      expect(handler).to receive(:call)

      described_class.new(params: params).call
    end

    it 'routes SUGGEST_TICKET_CREATION intent to Msteams::SuggestTicketCreationIntent' do
      params = message_received_params(intent: 'SUGGEST_TICKET_CREATION')
      handler = instance_double(ServiceBot::A3CallbackHandlers::Msteams::SuggestTicketCreationIntent, call: true)
      expect(ServiceBot::A3CallbackHandlers::Msteams::SuggestTicketCreationIntent).to receive(:new).with(params: expected_routed_params(params)).and_return(handler)
      expect(handler).to receive(:call)

      described_class.new(params: params).call
    end

    it 'records metrics with intent type and merged user id for VirtualAgent::Metrics' do
      params = message_received_params(intent: 'FEEDBACK')
      expect(VirtualAgent::Metrics).to receive(:new).with(
        hash_including(
          type: 'FEEDBACK',
          source: :ms_teams,
          params: hash_including(user_id: 1, channel_context: kind_of(Hash))
        )
      ).and_return(instance_double(VirtualAgent::Metrics, call: true))

      allow(ServiceBot::A3CallbackHandlers::Msteams::FeedbackIntent).to receive(:new).and_return(instance_double(ServiceBot::A3CallbackHandlers::Msteams::FeedbackIntent, call: true))

      described_class.new(params: params).call
    end

    it 'normalizes ActionController::Parameters with to_unsafe_h for routing and metrics' do
      ac = ActionController::Parameters.new(
        intent: 'MESSAGE',
        product_ticket_id: '42',
        product_user_id: 88,
        intent_params: { messages: [{ type: 'text', message_content: { content: 'Hello' } }] },
        metadata: {
          channel_context: {
            channel_type: 'ms_teams',
            scope: 'DM',
            event_type: 'message_received',
            user_email: 'user@example.com',
            channel_unique_id: 'tenant-1',
            request_id: 'req-1',
            fs_request_id: 'fs-1'
          }
        }
      )
      ac.permit!

      expect(VirtualAgent::Metrics).to receive(:new).with(
        hash_including(
          type: 'MESSAGE',
          source: :ms_teams,
          params: satisfy do |p|
            raw = p.respond_to?(:to_unsafe_h) ? p.to_unsafe_h : p
            h = raw.with_indifferent_access
            h[:user_id].to_i == 88 && h[:channel_context].present?
          end
        )
      ).and_return(instance_double(VirtualAgent::Metrics, call: true))

      handler = instance_double(ServiceBot::A3CallbackHandlers::Msteams::MessageIntent, call: true)
      expect(ServiceBot::A3CallbackHandlers::Msteams::MessageIntent).to receive(:new).with(params: expected_routed_params(ac)).and_return(handler)
      expect(handler).to receive(:call)

      described_class.new(params: ac).call
    end
  end
end
