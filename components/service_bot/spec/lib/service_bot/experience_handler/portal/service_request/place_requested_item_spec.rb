# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::ExperienceHandler::Portal::ServiceRequest::PlaceRequestedItem, type: :unit do
  include WorkspaceHelper
  include Catalog::ItemHelper

  before do
    @account.make_current
    allow(Catalog::Item).to receive(:validate_api_token).and_return(true)
    allow(ServiceBot::Freddy::Feedback).to receive(:new).and_return(double(call: true))
    allow(User).to receive(:current).and_return(@agent || User.first || FactoryBot.create(:user))
  end

  let!(:category) { create_service_category }
  let!(:item) do Account.current.catalog_items.create(
    category_id: create_service_category.id,
    visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published],
    name: "adobe indesign",
    agent_group_visibility: Catalog::Category::AGENT_GROUP_VISIBILITY[:visible_to_all]
  )
  end

  let(:payload) do
    {
      'channel_type': 'portal',
      'context': {},
      'data': { 'service_item_id': item.id },
      'action_id': 'FS_SERVICE_BOT_SUPPORT_PORTAL_EDIT_SERVICE_REQUEST',
      'metadata': {
        'conversation_id': '3bba5d96-fa28-4158-a63f-9157b7b246d1',
        'trace_id': 'aghsfgdhgg3bba5d96-fa28-4158-a63f-9157b7'
      },
      'user_context': { 'scope': 'DM' }
    }.with_indifferent_access
  end

  context 'when the item is found (positive case)' do
    it 'sends feedback and returns a success response with redirect_url' do
      payload[:metadata] = payload.dig(:metadata).merge('freddy_feedback': 'place_request_partial_form')
      response = described_class.new(params: payload).call
      expected_response = {response_code: 200, response_data: {success: true, actionId: "FS_SERVICE_BOT_SUPPORT_PORTAL_EDIT_SERVICE_REQUEST", context: {}, data: {redirect_url: "/support/catalog/items/#{item.display_id}"}, metadata: {conversation_id: "3bba5d96-fa28-4158-a63f-9157b7b246d1", trace_id: "aghsfgdhgg3bba5d96-fa28-4158-a63f-9157b7", version: "v1"}}}
      expect(response).to eq(expected_response)
    end
  end

  context 'when the item is not found (negative case)' do
    it 'returns a failure response with error details' do
      expect(ServiceBot::Freddy::Feedback).not_to receive(:new)
      expected_output_response = {response_code: 404, response_data: {success: false, actionId: "FS_SERVICE_BOT_SUPPORT_PORTAL_EDIT_SERVICE_REQUEST", context: {}, error: {code: "edit_service_request_action_failed", message: 'service item not found'}, metadata: {conversation_id: "3bba5d96-fa28-4158-a63f-9157b7b246d1", trace_id: "aghsfgdhgg3bba5d96-fa28-4158-a63f-9157b7", version: "v1"}}}
      payload[:data] = {service_item_id: -1}
      response = described_class.new(params: payload).call
      expect(response).to eq(expected_output_response)
    end
  end
end
