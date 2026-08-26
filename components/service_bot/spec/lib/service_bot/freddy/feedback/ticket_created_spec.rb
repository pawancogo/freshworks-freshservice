# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Freddy::Feedback::TicketCreated do
  describe '#call' do
    describe '#call' do
      it 'sends the feedback for click_read_more' do
        ticket_created = ServiceBot::Freddy::Feedback::TicketCreated.new(params: {ticket_id: 1, is_helpful: false}, trace_id: '28a3fc04-a2a4-4a83-a0a2-3e2102d02783')
        expect(ticket_created.call).to be_truthy
        expected_keys = %i(event_timestamp event_data event_source event_source_data product account_id action_epoch message_id feedback_type event_type is_helpful conversation_id va_v3_enabled)
        expect(ticket_created.send(:payload).keys).to match_array(expected_keys)
      end
    end
  end
end
