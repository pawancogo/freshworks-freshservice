# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Freddy::Feedback::ClickRaiseTicket do
  describe '#call' do
    it 'sends the feedback for click_raise_ticket' do
      click_raise_ticket = ServiceBot::Freddy::Feedback::ClickRaiseTicket.new(params: { is_helpful: false }, trace_id: '28a3fc04-a2a4-4a83-a0a2-3e2102d02783')
      expect(click_raise_ticket.call).to be_truthy
      expected_keys = %i(event_timestamp event_data event_source event_source_data product account_id action_epoch message_id feedback_type event_type is_helpful conversation_id va_v3_enabled)
      expect(click_raise_ticket.send(:payload).keys).to match_array(expected_keys)
    end
  end
end
