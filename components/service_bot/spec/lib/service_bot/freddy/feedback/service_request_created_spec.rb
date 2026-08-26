# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::Freddy::Feedback::ServiceRequestCreated do
  def expected_keys
    %i(event_timestamp event_data event_source event_source_data product account_id action_epoch message_id feedback_type event_type is_helpful service_item_id_at_source conversation_id va_v3_enabled)
  end
  describe '#call' do
    context 'when feedback_type is present' do
      it 'sends the feedback with feedback_type' do
        @account.make_current
        params = { item_id: 1, ticket_id: 1, event_source: ServiceBot::EVENT_SOURCE[:portal], feedback_type: 'service_item_suggest' }
        service_request_created = ServiceBot::Freddy::Feedback::ServiceRequestCreated.new(trace_id: '5a64bdfe-4e1d-4023-9e4f-e9f045d5a34d', params: params)
        expect(service_request_created.call).to be_truthy
        output = service_request_created.send(:payload)
        expect(output.keys).to match_array(expected_keys)
        output_without_timestamp = output.slice(*(expected_keys - %i(event_timestamp action_epoch)))
        expected_output = {
          event_data: {
            ticket_id: params[:ticket_id].to_s,
            ticket_service_item_id_at_source: params[:item_id].to_s
          },
          event_source: ServiceBot::EVENT_SOURCE[:portal],
          event_source_data: {},
          product: 'freshservice',
          account_id: @account.id.to_s,
          message_id: '5a64bdfe-4e1d-4023-9e4f-e9f045d5a34d',
          feedback_type: 'service_item_suggest',
          event_type: 'requester_created_service_request',
          is_helpful: nil,
          conversation_id: nil,
          service_item_id_at_source: params[:item_id].to_s,
          va_v3_enabled: false
        }
        expect(output_without_timestamp).to eq(expected_output)
      end
    end
    context 'when feedback_type is not present' do
      it 'sends the feedback with default feedback_type' do
        @account.make_current
        params = { item_id: 1, ticket_id: 1, event_source: ServiceBot::EVENT_SOURCE[:portal] }
        service_request_created = ServiceBot::Freddy::Feedback::ServiceRequestCreated.new(trace_id: '5a64bdfe-4e1d-4023-9e4f-e9f045d5a34d', params: params)
        expect(service_request_created.call).to be_truthy
        output = service_request_created.send(:payload)
        expect(output.keys).to match_array(expected_keys)
        output_without_timestamp = output.slice(*(expected_keys - %i(event_timestamp action_epoch)))
        expected_output = {
          event_data: {
            ticket_id: params[:ticket_id].to_s,
            ticket_service_item_id_at_source: params[:item_id].to_s
          },
          event_source: ServiceBot::EVENT_SOURCE[:portal],
          event_source_data: {},
          product: 'freshservice',
          account_id: @account.id.to_s,
          message_id: '5a64bdfe-4e1d-4023-9e4f-e9f045d5a34d',
          feedback_type: 'advice',
          event_type: 'requester_created_service_request',
          is_helpful: nil,
          conversation_id: nil,
          service_item_id_at_source: params[:item_id].to_s,
          va_v3_enabled: false
        }
        expect(output_without_timestamp).to eq(expected_output)
      end
    end
    context 'when event_source is present' do
      it 'sends the feedback with event_source' do
        params = { item_id: 1, ticket_id: 1, event_source: ServiceBot::EVENT_SOURCE[:ms_teams] }
        service_request_created = ServiceBot::Freddy::Feedback::ServiceRequestCreated.new(trace_id: '5a64bdfe-4e1d-4023-9e4f-e9f045d5a34d', params: params)
        expect(service_request_created.call).to be_truthy
        output = service_request_created.send(:payload)
        expect(output.keys).to match_array(expected_keys)
        output_without_timestamp = output.slice(*(expected_keys - %i(event_timestamp action_epoch)))
        expected_output = {
          event_data: {
            ticket_id: params[:ticket_id].to_s,
            ticket_service_item_id_at_source: params[:item_id].to_s
          },
          event_source: ServiceBot::EVENT_SOURCE[:ms_teams],
          event_source_data: {},
          product: 'freshservice',
          account_id: @account.id.to_s,
          message_id: '5a64bdfe-4e1d-4023-9e4f-e9f045d5a34d',
          feedback_type: 'advice',
          event_type: 'requester_created_service_request',
          is_helpful: nil,
          conversation_id: nil,
          service_item_id_at_source: params[:item_id].to_s,
          va_v3_enabled: false
        }
        expect(output_without_timestamp).to eq(expected_output)
      end
    end
    context 'when event_source is not present' do
      it 'sends the feedback with default event_source' do
        params = { item_id: 1, ticket_id: 1 }
        service_request_created = ServiceBot::Freddy::Feedback::ServiceRequestCreated.new(trace_id: '5a64bdfe-4e1d-4023-9e4f-e9f045d5a34d', params: params)
        expect(service_request_created.call).to be_truthy
        output = service_request_created.send(:payload)
        expect(output.keys).to match_array(expected_keys)
        output_without_timestamp = output.slice(*(expected_keys - %i(event_timestamp action_epoch)))
        expected_output = {
          event_data: {
            ticket_id: params[:ticket_id].to_s,
            ticket_service_item_id_at_source: params[:item_id].to_s
          },
          event_source: ServiceBot::EVENT_SOURCE[:portal],
          event_source_data: {},
          product: 'freshservice',
          account_id: @account.id.to_s,
          message_id: '5a64bdfe-4e1d-4023-9e4f-e9f045d5a34d',
          feedback_type: 'advice',
          event_type: 'requester_created_service_request',
          is_helpful: nil,
          conversation_id: nil,
          service_item_id_at_source: params[:item_id].to_s,
          va_v3_enabled: false
        }
        expect(output_without_timestamp).to eq(expected_output)
      end
    end
  end
end
