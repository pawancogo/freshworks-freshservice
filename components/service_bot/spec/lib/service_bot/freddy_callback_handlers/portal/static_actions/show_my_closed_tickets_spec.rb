# frozen_string_literal: true

require 'spec_helper'
require_relative '../portal_intent_params_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Portal::StaticActions::ShowMyClosedTickets, type: :unit do
  include PortalIntentParamsHelper

  let(:intent_instance) { described_class.new(params: show_my_closed_tickets_params) }

  describe '#scope' do
    it 'returns :resolved_and_closed_tickets' do
      expect(intent_instance.send(:scope)).to eq(:resolved_and_closed_tickets)
    end
  end

  describe '#status' do
    it 'returns :resolved' do
      expect(intent_instance.send(:status)).to eq(:resolved)
    end
  end
end
