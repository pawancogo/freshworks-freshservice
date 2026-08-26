# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::Unknown::Dm, type: :unit do
  def params(intent_type:, nlu_intent: nil)
    {
      query_text: 'test query',
      message_id: 'msg-trace-1',
      conversation_id: 'conv-123',
      channel_context: {
        scope: 'DM',
        channel_type: 'GCHAT',
        user_email: 'agent@example.com',
        channel_unique_id: 'gchat-ws',
        channel_message_id: 'msg-1'
      },
      responses: [
        {
          intent_type: intent_type,
          nlu_intent: nlu_intent,
          intent_meta: {}
        }
      ]
    }.with_indifferent_access
  end

  describe '#call' do
    context 'when intent_type is hybrid (results not found)' do
      it 'delegates to ResultsNotFound handler' do
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::Unknown::Dm::ResultsNotFound).to receive(:call).and_return('success')
        expect(described_class.new(params: params(intent_type: 'hybrid')).call).to eq('success')
      end
    end

    context 'when intent_type is service_items (results not found)' do
      it 'delegates to ResultsNotFound handler' do
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::Unknown::Dm::ResultsNotFound).to receive(:call).and_return('success')
        expect(described_class.new(params: params(intent_type: 'service_items')).call).to eq('success')
      end
    end

    context 'when intent_type is solution_articles (results not found)' do
      it 'delegates to ResultsNotFound handler' do
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::Unknown::Dm::ResultsNotFound).to receive(:call).and_return('success')
        expect(described_class.new(params: params(intent_type: 'solution_articles')).call).to eq('success')
      end
    end

    context 'when intent_type is unknown with nlu_intent = hybrid' do
      it 'delegates to ResultsNotFound handler (uses nlu_intent for routing)' do
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::Unknown::Dm::ResultsNotFound).to receive(:call).and_return('success')
        expect(described_class.new(params: params(intent_type: 'unknown', nlu_intent: 'hybrid')).call).to eq('success')
      end
    end

    context 'when intent_type is a non-results-not-found type' do
      it 'delegates to Default handler' do
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::Unknown::Dm::Default).to receive(:call).and_return('success')
        expect(described_class.new(params: params(intent_type: 'static_actions')).call).to eq('success')
      end
    end

    context 'when intent_type is unknown with non-results nlu_intent' do
      it 'delegates to Default handler' do
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::Unknown::Dm::Default).to receive(:call).and_return('success')
        expect(described_class.new(params: params(intent_type: 'unknown', nlu_intent: 'static_actions')).call).to eq('success')
      end
    end
  end

  describe '#RESULTS_NOT_FOUND_INTENT_TYPES' do
    it 'includes service_items, solution_articles, and hybrid' do
      expect(described_class::RESULTS_NOT_FOUND_INTENT_TYPES).to include('service_items', 'solution_articles', 'hybrid')
    end
  end
end
