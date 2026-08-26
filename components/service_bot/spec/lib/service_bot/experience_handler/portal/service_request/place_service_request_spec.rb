# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::ExperienceHandler::Portal::ServiceRequest::PlaceServiceRequest, type: :unit do
  include WorkspaceHelper
  include TicketHelper
  include Catalog::ItemHelper

  before do
    @account.make_current
    allow(User).to receive(:current).and_return(@agent || User.first || FactoryBot.create(:user))
    allow(Catalog::Item).to receive(:validate_api_token).and_return(true)
    allow(ServiceBot::Freddy::Feedback).to receive(:new).and_return(double(call: true))
  end

  let!(:category) { create_service_category }
  let!(:item) do
    create_service_item(category.id)
  end

  let(:payload) do
    {
      'channel_type': 'portal',
      'context': {},
      'data': { 'service_item_id': item.id },
      'action_id': 'FS_SERVICE_BOT_SUPPORT_PORTAL_PLACE_SERVICE_REQUEST',
      'metadata': {
        'conversation_id': '3bba5d96-fa28-4158-a63f-9157b7b246d1',
        'trace_id': 'aghsfgdhgg3bba5d96-fa28-4158-a63f-9157b7b'
      },
      'user_context': { 'scope': 'DM' }
    }.with_indifferent_access
  end

  subject { described_class.new(params: payload) }

  context 'when the item is found (positive case)' do
    it 'sends feedback and returns a success response with redirect_url' do
      payload[:metadata] = payload.dig(:metadata).merge('freddy_feedback': 'browse_service_catalog_clicked')
      expected_output_response = {response_code: 200, response_data: {success: true, actionId: "FS_SERVICE_BOT_SUPPORT_PORTAL_PLACE_SERVICE_REQUEST", context: {}, data: {redirect_url: "/support/catalog/items/#{item.display_id}"}, metadata: {conversation_id: "3bba5d96-fa28-4158-a63f-9157b7b246d1", trace_id: "aghsfgdhgg3bba5d96-fa28-4158-a63f-9157b7b", version: "v1"}}}
      response = subject.call
      expect(response).to eq(expected_output_response)
    end
  end

  context 'when the item is not found (negative case)' do
    it 'returns a failure response with error details' do
      expect(ServiceBot::Freddy::Feedback).not_to receive(:new)
      expected_output_response = {response_code: 404, response_data: {success: false, actionId: "FS_SERVICE_BOT_SUPPORT_PORTAL_PLACE_SERVICE_REQUEST", context: {}, error: {code: "place_service_request_action_failed", message: "service item not found"}, metadata: {conversation_id: "3bba5d96-fa28-4158-a63f-9157b7b246d1", trace_id: "aghsfgdhgg3bba5d96-fa28-4158-a63f-9157b7b", version: "v1"}}}
      payload[:data] = { catalog_item_id:  -1 }
      response = described_class.new(params: payload).call
      expect(response).to eq(expected_output_response)
    end
  end
end
