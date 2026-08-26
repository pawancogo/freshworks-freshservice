# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Freddy::Feedback::BrowseServiceCatalogClicked do

  def expected_keys
    %i(event_timestamp event_data event_source event_source_data product account_id action_epoch message_id feedback_type event_type is_helpful conversation_id va_v3_enabled)
  end

  describe '#call' do
    it 'sends feedback to Freddy' do
      browse_service_catalog_clicked = ServiceBot::Freddy::Feedback::BrowseServiceCatalogClicked.new(params: {}, trace_id: '5a64bdfe-4e1d-4023-9e4f-e9f045d5a34d')
      expect(browse_service_catalog_clicked.call).to be_truthy
      output = browse_service_catalog_clicked.send(:payload)
      expect(output.keys).to match_array(expected_keys)
      output_without_timestamp = output.slice(*(expected_keys - %i(event_timestamp action_epoch)))
      expected_output = { event_data: {}, event_source: 'freshservice::portal', event_source_data: {}, product: 'freshservice', account_id: @account.id.to_s, message_id: '5a64bdfe-4e1d-4023-9e4f-e9f045d5a34d', feedback_type: 'advice', event_type: 'visit_service_catalog', is_helpful: nil, conversation_id: nil, va_v3_enabled: false }
      expect(output_without_timestamp).to eq(expected_output)
    end
  end
end
