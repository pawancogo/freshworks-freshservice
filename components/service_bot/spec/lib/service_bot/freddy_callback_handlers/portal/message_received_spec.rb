# frozen_string_literal: true

require 'spec_helper'
require_relative 'portal_intent_params_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Portal::MessageReceived, type: :unit do
  include PortalIntentParamsHelper

  describe '#call' do
    context 'when intent type is smalltalk' do
      it 'calls the smalltalk intent handler' do
        expect_any_instance_of(::ServiceBot::FreddyCallbackHandlers::Portal::SmalltalkIntent).to receive(:call)
        described_class.new(params: smalltalk_params).call
      end
    end

    context 'when intent type is solution_articles' do
      it 'calls the solution articles intent handler' do
        expect_any_instance_of(::ServiceBot::FreddyCallbackHandlers::Portal::SolutionArticlesIntent).to receive(:call)
        described_class.new(params: solution_articles_params).call
      end
    end

    context 'when intent type is unknown' do
      it 'calls the unknown intent handler' do
        expect_any_instance_of(::ServiceBot::FreddyCallbackHandlers::Portal::UnknownIntent).to receive(:call)
        described_class.new(params: unknown_params).call
      end
    end

    context 'when intent type is static_action' do
      it 'calls the static action intent handler' do
        expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Portal::StaticActionsIntent).to receive(:call)
        described_class.new(params: static_action_params).call
      end
    end
  end

  describe '#intent_type' do
    it 'returns the intent type from freddy response' do
      message_received = described_class.new(params: smalltalk_params)
      expect(message_received.send(:intent_type)).to eq('smalltalk')
    end
  end
end
