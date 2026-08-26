# frozen_string_literal: true

require 'spec_helper'
require_relative 'message_received_payload_helper'
RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::MessageReceived do
  include MessageReceivedPayloadHelper

  context 'when intent_type is solution_articles' do
    it 'calls the solution articles handler' do
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::SolutionArticlesIntent).to receive(:call).and_return('solution success')
      expect(ServiceBot::FreddyCallbackHandlers::Msteams::MessageReceived.new(params: solution_params).call).to eq('solution success')
    end
  end

  context 'when intent_type is service_items' do
    it 'calls the service items handler' do
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::ServiceItemsIntent).to receive(:call).and_return('service item success')
      expect(ServiceBot::FreddyCallbackHandlers::Msteams::MessageReceived.new(params: service_item_params).call).to eq('service item success')
    end
  end

  context 'when intent_type is unknown' do
    it 'calls the unknown intent handler' do
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent).to receive(:call).and_return('unknown intent success')
      expect(ServiceBot::FreddyCallbackHandlers::Msteams::MessageReceived.new(params: unknown_intent_params).call).to eq('unknown intent success')
    end
  end

  context 'when intent_type is hybrid' do
    it 'calls the hybrid intent handler' do
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::HybridIntent).to receive(:call).and_return('hybrid intent success')
      expect(ServiceBot::FreddyCallbackHandlers::Msteams::MessageReceived.new(params: hybrid_intent_params).call).to eq('hybrid intent success')
    end
  end

  context 'when intent_type is smalltalk' do
    it 'calls the smalltalk intent handler' do
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::SmalltalkIntent).to receive(:call).and_return('smalltalk intent success')
      expect(ServiceBot::FreddyCallbackHandlers::Msteams::MessageReceived.new(params: smalltalk_intent_params).call).to eq('smalltalk intent success')
    end
  end

  context 'when intent_type is static actions' do
    it 'calls the static actions intent handler' do
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::StaticActionsIntent).to receive(:call).and_return('static actions intent success')
      expect(ServiceBot::FreddyCallbackHandlers::Msteams::MessageReceived.new(params: static_actions_intent_params).call).to eq('static actions intent success')
    end
  end

  context 'when intent_type is gibberish' do
    it 'calls the unknown intent handler' do
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent).to receive(:call).and_return('gibberish intent success')
      expect(ServiceBot::FreddyCallbackHandlers::Msteams::MessageReceived.new(params: gibberish_intent_params).call).to eq('gibberish intent success')
    end
  end

  context 'when multi modal support is enabled' do
    it 'call the respective intent_handler and process the attachment summary' do
      allow_any_instance_of(Account).to receive(:mee_multi_modal_support?).and_return(true)
      message_received = ServiceBot::FreddyCallbackHandlers::Msteams::MessageReceived.new(params: static_actions_intent_params)
      allow(message_received).to receive(:handle_attachment_processing_status).and_call_original
      allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Msteams::StaticActionsIntent).to receive(:call).and_return('static actions intent success')
      result = message_received.call
      expect(result).to eq('static actions intent success')
      expect(message_received).to have_received(:handle_attachment_processing_status)
    end
  end

  context 'initialize params normalization' do
    it 'stores params with indifferent access in initialize' do
      handler = described_class.new(params: { 'responses' => [{ 'intent_type' => 'unknown' }] })

      expect(handler.instance_variable_get(:@params)[:responses].first[:intent_type]).to eq('unknown')
    end
  end
end
