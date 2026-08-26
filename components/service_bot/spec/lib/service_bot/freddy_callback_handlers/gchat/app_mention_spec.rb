# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::AppMention, type: :unit do
  def base_params
    {
      product: 'freshservice',
      conversation_id: 'a14cda08-37e5-488b-8617-ff890519a727',
      message_id: '24851e3d-c6a0-443d-a0c6-5a8939d4befa',
      query_text: 'test',
      channel_context: {
        channel_type: 'GCHAT',
        scope: 'GROUP',
        group_id: '33000005005',
        event_type: 'app_mention',
        channel_message_id: 'msg-1',
        channel_thread_id: nil,
        channel_unique_id: 'gchat-ws',
        user_email: 'agent@example.com',
        account_id: 1
      },
      responses: [{ intent_type: 'solution_articles', intent_meta: {} }]
    }.with_indifferent_access
  end

  before do
    allow(VirtualAgent::Metrics).to receive(:new).and_return(instance_double(VirtualAgent::Metrics, call: nil))
  end

  context 'when intent_type is solution_articles' do
    it 'calls the solution articles handler' do
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::SolutionArticlesIntent).to receive(:call).and_return('solution success')
      expect(described_class.new(params: base_params).call).to eq('solution success')
    end
  end

  context 'when intent_type is service_items' do
    it 'calls the service items handler' do
      params = base_params.deep_merge(responses: [{ intent_type: 'service_items', intent_meta: {} }])
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::ServiceItemsIntent).to receive(:call).and_return('items success')
      expect(described_class.new(params: params).call).to eq('items success')
    end
  end

  context 'when intent_type is unknown' do
    it 'calls the unknown intent handler' do
      params = base_params.deep_merge(responses: [{ intent_type: 'unknown', intent_meta: {} }])
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::UnknownIntent).to receive(:call).and_return('unknown success')
      expect(described_class.new(params: params).call).to eq('unknown success')
    end
  end

  context 'when intent_type is loading' do
    it 'calls the loading intent handler' do
      params = base_params.deep_merge(responses: [{ intent_type: 'loading', intent_meta: {} }])
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::LoadingIntent).to receive(:call).and_return('loading success')
      expect(described_class.new(params: params).call).to eq('loading success')
    end
  end

  context 'when intent_type is smalltalk' do
    it 'calls the smalltalk handler' do
      params = base_params.deep_merge(responses: [{ intent_type: 'smalltalk', intent_meta: {} }])
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::SmalltalkIntent).to receive(:call).and_return('smalltalk success')
      expect(described_class.new(params: params).call).to eq('smalltalk success')
    end
  end

  context 'when intent_type is static_actions' do
    it 'calls the static actions handler' do
      params = base_params.deep_merge(responses: [{ intent_type: 'static_actions', intent_meta: { action: 'educate_user' } }])
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::StaticActionsIntent).to receive(:call).and_return('static success')
      expect(described_class.new(params: params).call).to eq('static success')
    end
  end

  context 'when intent_type is create_service_request' do
    it 'calls the create service request handler' do
      params = base_params.deep_merge(
        responses: [{ intent_type: 'create_service_request', intent_meta: { service_item_id: 1, fields: [] } }]
      )
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::CreateServiceRequestIntent).to receive(:call).and_return('sr success')
      expect(described_class.new(params: params).call).to eq('sr success')
    end
  end

  context 'when intent_type is service_request_multiturn' do
    it 'calls the multiturn handler' do
      params = base_params.deep_merge(responses: [{ intent_type: 'service_request_multiturn', intent_meta: {} }])
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::ServiceRequestMultiturn).to receive(:call).and_return('mt success')
      expect(described_class.new(params: params).call).to eq('mt success')
    end
  end

  context 'when intent_type is review_service_request' do
    it 'calls SrReview' do
      params = base_params.deep_merge(responses: [{ intent_type: 'review_service_request', intent_meta: {} }])
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::SrReview).to receive(:call).and_return('review success')
      expect(described_class.new(params: params).call).to eq('review success')
    end
  end

  context 'when intent_type is create_service_request_partial_form' do
    it 'calls SrPartialFormFill' do
      params = base_params.deep_merge(responses: [{ intent_type: 'create_service_request_partial_form', intent_meta: {} }])
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::SrPartialFormFill).to receive(:call).and_return('partial success')
      expect(described_class.new(params: params).call).to eq('partial success')
    end
  end

  it 'records metrics with lowercase channel source' do
    metrics = instance_double(VirtualAgent::Metrics, call: nil)
    expect(VirtualAgent::Metrics).to receive(:new).with(hash_including(type: 'solution_articles', source: 'gchat')).and_return(metrics)
    allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::SolutionArticlesIntent).to receive(:call)
    described_class.new(params: base_params).call
  end
end
