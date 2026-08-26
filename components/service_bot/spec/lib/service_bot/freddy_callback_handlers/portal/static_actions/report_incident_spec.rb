# frozen_string_literal: true

require 'spec_helper'
require_relative '../portal_intent_params_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Portal::StaticActions::ReportIncident, type: :unit do
  include PortalIntentParamsHelper

  before { @agent.make_current }
  before_all do
    Account.current.main_portal_from_cache.make_current
    @agent.make_current
  end

  describe '#call' do
    it 'posts message with raise ticket template' do
      expect_any_instance_of(ServiceBot::Rts::PushToRts).to receive(:call).once
      described_class.new(params: report_incident_params).call
    end
  end

  describe '#template_name' do
    it 'returns :simple_message' do
      intent_instance = described_class.new(params: report_incident_params)
      expect(intent_instance.send(:template_name)).to eq(:simple_message)
    end
  end

  describe '#template_params' do
    it 'returns the expected template parameters' do
      intent_instance = described_class.new(params: report_incident_params)
      template_params = intent_instance.send(:template_params)
      expect(template_params).to have_key(:message)
      expect(template_params).to have_key(:raise_a_ticket)
      expect(template_params[:raise_a_ticket]).to be true
    end
  end
end
