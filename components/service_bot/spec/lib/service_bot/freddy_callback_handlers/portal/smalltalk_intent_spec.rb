# frozen_string_literal: true

require 'spec_helper'
require_relative 'portal_intent_params_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Portal::SmalltalkIntent, type: :unit do
  include PortalIntentParamsHelper

  let(:intent_instance) { described_class.new(params: smalltalk_params) }

  describe '#template_name' do
    it 'returns :simple_message' do
      expect(intent_instance.send(:template_name)).to eq(:simple_message)
    end
  end

  describe '#template_params' do
    it 'has required message key with message text' do
      template_params = intent_instance.send(:template_params)
      expect(template_params).to have_key(:message)
      expect(template_params[:message]).to eq('Hello there!')
    end
  end
end
