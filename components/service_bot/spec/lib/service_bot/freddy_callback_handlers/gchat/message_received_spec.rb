# frozen_string_literal: true

require 'rails_helper'
require_relative 'message_received_payload_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::MessageReceived, type: :unit do
  include MessageReceivedPayloadHelper

  before do
    allow(VirtualAgent::Metrics).to receive(:new).and_return(instance_double(VirtualAgent::Metrics, call: nil))
  end

  context 'when intent_type is solution_articles' do
    it 'calls the solution articles intent handler' do
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::SolutionArticlesIntent).to receive(:call).and_return('solution success')
      expect(described_class.new(params: solution_articles_params).call).to eq('solution success')
    end
  end

  context 'when intent_type is service_items' do
    it 'calls the service items intent handler' do
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::ServiceItemsIntent).to receive(:call).and_return('service items success')
      expect(described_class.new(params: service_items_params).call).to eq('service items success')
    end
  end

  context 'when intent_type is unknown' do
    it 'calls the unknown intent handler' do
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::UnknownIntent).to receive(:call).and_return('unknown intent success')
      expect(described_class.new(params: unknown_intent_params).call).to eq('unknown intent success')
    end
  end

  context 'when intent_type is hybrid' do
    it 'calls the default unknown intent handler' do
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::UnknownIntent).to receive(:call).and_return('hybrid intent success')
      expect(described_class.new(params: hybrid_intent_params).call).to eq('hybrid intent success')
    end
  end

  context 'when intent_type is smalltalk' do
    it 'calls the smalltalk intent handler' do
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::SmalltalkIntent).to receive(:call).and_return('smalltalk intent success')
      expect(described_class.new(params: smalltalk_intent_params).call).to eq('smalltalk intent success')
    end
  end

  context 'when intent_type is static_actions' do
    it 'calls the static actions intent handler' do
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::StaticActionsIntent).to receive(:call).and_return('static actions intent success')
      expect(described_class.new(params: static_actions_intent_params).call).to eq('static actions intent success')
    end
  end

  context 'when intent_type is gibberish' do
    it 'calls the default unknown intent handler' do
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::UnknownIntent).to receive(:call).and_return('gibberish intent success')
      expect(described_class.new(params: gibberish_intent_params).call).to eq('gibberish intent success')
    end
  end

  context 'when intent_type is loading' do
    it 'calls the loading intent handler' do
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::LoadingIntent).to receive(:call).and_return('loading success')
      expect(described_class.new(params: loading_intent_params).call).to eq('loading success')
    end
  end

  context 'when intent_type is create_service_request' do
    it 'calls the create service request intent handler' do
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::CreateServiceRequestIntent).to receive(:call).and_return('create sr success')
      expect(described_class.new(params: create_service_request_intent_params).call).to eq('create sr success')
    end
  end

  context 'when intent_type is create_service_request_edited' do
    it 'calls the create service request intent handler' do
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::CreateServiceRequestIntent).to receive(:call).and_return('create sr edited success')
      expect(described_class.new(params: create_service_request_edited_intent_params).call).to eq('create sr edited success')
    end
  end

  context 'when intent_type is service_request_multiturn' do
    it 'calls the service request multiturn handler' do
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::ServiceRequestMultiturn).to receive(:call).and_return('multiturn success')
      expect(described_class.new(params: service_request_multiturn_params).call).to eq('multiturn success')
    end
  end

  context 'when intent_type is review_service_request' do
    it 'calls the sr review handler' do
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::SrReview).to receive(:call).and_return('review success')
      expect(described_class.new(params: review_service_request_params).call).to eq('review success')
    end
  end

  context 'when intent_type is create_service_request_partial_form' do
    it 'calls the partial form fill handler' do
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::SrPartialFormFill).to receive(:call).and_return('partial form success')
      expect(described_class.new(params: create_service_request_partial_form_params).call).to eq('partial form success')
    end
  end

  context 'when intent_type is create_service_request_complex_form' do
    it 'calls the partial form fill handler' do
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::SrPartialFormFill).to receive(:call).and_return('complex form success')
      expect(described_class.new(params: create_service_request_complex_form_params).call).to eq('complex form success')
    end
  end

  describe '#freddy_response and #intent_type (private)' do
    it 'reads the first response and its intent_type' do
      p = loading_intent_params
      handler = described_class.new(params: p)
      expect(handler.send(:freddy_response)[:intent_type]).to eq('loading')
      expect(handler.send(:intent_type)).to eq('loading')
    end
  end

  describe '#initialize' do
    it 'stores params' do
      p = loading_intent_params
      expect(described_class.new(params: p).instance_variable_get(:@params)).to eq(p)
    end
  end

  describe '#track_metrics (private)' do
    it 'records virtual agent metrics with the intent type and gchat source' do
      metrics = instance_double(VirtualAgent::Metrics, call: nil)
      expect(VirtualAgent::Metrics).to receive(:new).with(
        type: 'loading',
        params: loading_intent_params,
        source: :gchat
      ).and_return(metrics)
      described_class.new(params: loading_intent_params).send(:track_metrics)
    end
  end
end
