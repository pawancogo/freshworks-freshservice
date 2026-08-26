# frozen_string_literal: true

require 'spec_helper'
require_relative '../portal_intent_params_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Portal::StaticActions::ShowMyTickets, type: :unit do
  include PortalIntentParamsHelper

  before { @agent.make_current }
  before_all do
    Account.current.main_portal_from_cache.make_current
    @agent.make_current
  end

  describe '#call' do
    it 'posts message to RTS' do
      expect_any_instance_of(ServiceBot::Rts::PushToRts).to receive(:call).once
      described_class.new(params: show_my_tickets_params).call
    end
  end

  describe '#scope' do
    it 'returns :unresolved' do
      intent_instance = described_class.new(params: show_my_tickets_params)
      expect(intent_instance.send(:scope)).to eq(:unresolved)
    end
  end

  describe '#status' do
    it 'returns :open' do
      intent_instance = described_class.new(params: show_my_tickets_params)
      expect(intent_instance.send(:status)).to eq(:open)
    end
  end
end
