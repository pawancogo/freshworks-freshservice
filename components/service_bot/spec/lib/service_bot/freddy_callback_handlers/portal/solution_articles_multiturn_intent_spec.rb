# frozen_string_literal: true

require 'spec_helper'
require_relative 'portal_intent_params_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Portal::SolutionArticlesMultiturnIntent, type: :unit do
  include PortalIntentParamsHelper

  let(:intent_instance) { described_class.new(params: solution_articles_multiturn_params) }

  describe '#template_name' do
    it 'returns :simple_message' do
      expect(intent_instance.send(:template_name)).to eq(:simple_message)
    end
  end

  describe '#template_params' do
    it 'has required message key with summarized content' do
      template_params = intent_instance.send(:template_params)
      expect(template_params).to have_key(:message)
      expect(template_params[:message]).to eq('This is a summarized response.')
    end
  end
end
