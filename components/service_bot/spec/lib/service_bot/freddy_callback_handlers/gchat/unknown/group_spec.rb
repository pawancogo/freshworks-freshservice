# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::Unknown::Group, type: :unit do
  include Catalog::ItemHelper

  before_all do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  def gchat_group_params(intent_type: 'unknown', nlu_intent: 'service_items')
    {
      query_text: 'test query',
      message_id: '24851e3d-c6a0-443d-a0c6-5a8939d4befa',
      conversation_id: 'a14cda08-37e5-488b-8617-ff890519a727',
      channel_context: {
        user_email: @agent.email,
        account_id: Account.current.id,
        group_id: '1000001738',
        channel_unique_id: 'gchat-1234',
        event_type: 'message_received',
        channel_type: 'GCHAT',
        channel_id: 7839866231326600499,
        channel_thread_id: nil,
        channel_message_id: 'msg-123',
        markdown_text: nil,
        scope: 'GROUP'
      },
      responses: [
        {
          intent_type: intent_type,
          nlu_intent: nlu_intent,
          intent_meta: { status: nil }
        }
      ]
    }.with_indifferent_access
  end

  describe '#call' do
    context 'when intent resolves to service_items (unknown + nlu)' do
      it 'delegates to ResultsNotFound' do
        params = gchat_group_params(intent_type: 'unknown', nlu_intent: 'service_items')
        handler_double = instance_double(ServiceBot::FreddyCallbackHandlers::Gchat::Unknown::Group::ResultsNotFound, call: true)
        expect(ServiceBot::FreddyCallbackHandlers::Gchat::Unknown::Group::ResultsNotFound).to receive(:new).with(params: params).and_return(handler_double)

        described_class.new(params: params).call

        expect(handler_double).to have_received(:call)
      end
    end

    context 'when intent resolves to solution_articles' do
      it 'delegates to ResultsNotFound' do
        params = gchat_group_params(intent_type: 'unknown', nlu_intent: 'solution_articles')
        handler_double = instance_double(ServiceBot::FreddyCallbackHandlers::Gchat::Unknown::Group::ResultsNotFound, call: true)
        expect(ServiceBot::FreddyCallbackHandlers::Gchat::Unknown::Group::ResultsNotFound).to receive(:new).with(params: params).and_return(handler_double)

        described_class.new(params: params).call

        expect(handler_double).to have_received(:call)
      end
    end

    context 'when intent resolves to hybrid' do
      it 'delegates to ResultsNotFound' do
        params = gchat_group_params(intent_type: 'unknown', nlu_intent: 'hybrid')
        handler_double = instance_double(ServiceBot::FreddyCallbackHandlers::Gchat::Unknown::Group::ResultsNotFound, call: true)
        expect(ServiceBot::FreddyCallbackHandlers::Gchat::Unknown::Group::ResultsNotFound).to receive(:new).with(params: params).and_return(handler_double)

        described_class.new(params: params).call

        expect(handler_double).to have_received(:call)
      end
    end

    context 'when intent is hybrid (not unknown)' do
      it 'delegates to ResultsNotFound using intent_type' do
        params = gchat_group_params(intent_type: 'hybrid', nlu_intent: 'hybrid')
        handler_double = instance_double(ServiceBot::FreddyCallbackHandlers::Gchat::Unknown::Group::ResultsNotFound, call: true)
        expect(ServiceBot::FreddyCallbackHandlers::Gchat::Unknown::Group::ResultsNotFound).to receive(:new).with(params: params).and_return(handler_double)

        described_class.new(params: params).call

        expect(handler_double).to have_received(:call)
      end
    end

    context 'when intent_type is not a results-not-found type' do
      it 'delegates to Default' do
        params = gchat_group_params(intent_type: 'unknown', nlu_intent: 'other_nlu')
        handler_double = instance_double(ServiceBot::FreddyCallbackHandlers::Gchat::Unknown::Group::Default, call: true)
        expect(ServiceBot::FreddyCallbackHandlers::Gchat::Unknown::Group::Default).to receive(:new).with(params: params).and_return(handler_double)

        described_class.new(params: params).call

        expect(handler_double).to have_received(:call)
      end
    end
  end

  describe '#intent_type' do
    context 'when intent is "unknown"' do
      it 'returns nlu_intent' do
        group_obj = described_class.new(params: gchat_group_params(intent_type: 'unknown', nlu_intent: 'service_items'))
        expect(group_obj.send(:intent_type)).to eq('service_items')
      end
    end

    context 'when intent is not "unknown"' do
      it 'returns intent' do
        group_obj = described_class.new(params: gchat_group_params(intent_type: 'hybrid', nlu_intent: 'hybrid'))
        expect(group_obj.send(:intent_type)).to eq('hybrid')
      end
    end
  end
end
