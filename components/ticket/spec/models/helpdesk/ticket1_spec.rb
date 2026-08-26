# frozen_string_literal: true

# Isolated examples for Helpdesk::Ticket (split from ticket_spec.rb for faster runs).
require_relative '../../spec_helper'

RSpec.describe Helpdesk::Ticket, type: :model do
  describe '.filter_conditions', :spam_updated_since_filter do
    describe 'updated_since' do
      # Classification: Medium
      # Type: Edge Case
      # Scenario: Ensure `updated_since` condition does not force `spam = false`
      # Impact: Prevents regression where spam + updated_since filters exclude valid spam tickets
      it 'does not include spam in conditions so controller default_conditions (spam: false) applies, and spam filter can overwrite when both spam and updated_since are used' do
        ticket_filter = double('TicketFilter', updated_since: 1.day.ago.iso8601)
        conditions = described_class.filter_conditions(ticket_filter, double('User', id: 1))[:updated_since][:conditions]

        expect(conditions).to be_an(Array)
        expect(conditions.first).to include('helpdesk_tickets.updated_at >= ?')
        expect(conditions.first).not_to include('spam = false')
      end
    end
  end
end
