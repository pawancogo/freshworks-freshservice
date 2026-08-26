# frozen_string_literal: true

require 'spec_helper'
require_relative '../portal_intent_params_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Portal::StaticActions::ShowMyPendingTickets, type: :unit do
  include PortalIntentParamsHelper

  let(:intent_instance) { described_class.new(params: show_my_pending_tickets_params) }

  describe '#scope' do
    it 'returns :unresolved' do
      expect(intent_instance.send(:scope)).to eq(:unresolved)
    end
  end

  describe '#status' do
    it 'returns :pending' do
      expect(intent_instance.send(:status)).to eq(:pending)
    end
  end
end
