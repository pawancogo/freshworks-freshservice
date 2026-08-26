# frozen_string_literal: true

require_relative '../../../../spec_helper'

RSpec.describe Policy::Concerns::Escalations, type: :model do
  # Test via XlaPolicy, the only model that includes this concern
  describe 'included in Policy::Ticket::XlaPolicy' do
    it 'adds has_one :escalation association' do
      expect(Policy::Ticket::XlaPolicy.reflect_on_all_associations(:has_one).map(&:name)).to include(:escalation)
    end

    it 'responds to #escalations' do
      expect(Policy::Ticket::XlaPolicy.new).to respond_to(:escalations)
    end

    describe '#escalations' do
      it 'returns empty hash when no escalation record exists' do
        policy = Policy::Ticket::XlaPolicy.new
        expect(policy.escalations).to eq({})
      end

      it 'returns escalation_config from associated escalation when present' do
        policy = Policy::Ticket::XlaPolicy.new
        escalation = Policy::Escalation.new
        escalation.escalation_config = { 'level_1' => { 'time' => 60 } }
        allow(policy).to receive(:escalation).and_return(escalation)
        expect(policy.escalations).to eq({ 'level_1' => { 'time' => 60 } })
      end
    end
  end
end
