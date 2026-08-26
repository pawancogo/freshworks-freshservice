# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Freddy::Feedback::ClickPlaceRequest do

  describe '#call' do
    it 'calls ServiceBot::Freddy::Feedback for click on place request' do
      # stub
      allow_any_instance_of(ServiceBot::Freddy::Feedback).to receive(:call).and_return('success')
      # stub
      place_request = ServiceBot::Freddy::Feedback::ClickPlaceRequest.new(params: {item_display_id: @account.catalog_items.first.display_id}, trace_id: '28a3fc04-a2a4-4a83-a0a2-3e2102d02783')
      expect(place_request.call).to be_truthy
      expected_keys = %i(event_timestamp event_data event_source event_source_data product account_id action_epoch message_id feedback_type event_type is_helpful service_item_id_at_source conversation_id va_v3_enabled)
      expect(place_request.send(:payload).keys).to match_array(expected_keys)
    end
  end
end
