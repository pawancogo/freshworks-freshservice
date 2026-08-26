# frozen_string_literal: true
require 'spec_helper'
require_relative 'payload_helper'
RSpec.describe ServiceBot::ExperienceHandler::Msteams::ServiceRequest::RequestedItemFormOpen do
  include Catalog::ItemHelper
  include PayloadHelper

  describe '#call' do
    context 'when requested catalog item does not exists' do
      it 'returns item does not exists error' do
        @agent.make_current
        expect(ServiceBot::ExperienceHandler::Msteams::ServiceRequest::RequestedItemFormOpen.new(params: place_request_payload(display_id: nil)).call).to eq(item_not_found_expected_response)
      end

      context 'when user does not have access to the catalog item' do
        it 'returns access not present error' do
          add_new_user(@account).make_current
          allow_any_instance_of(ServiceBot::ExperienceHandler::Msteams::ServiceRequest::RequestedItemFormOpen).to receive(:group_visibilities_present?).and_return(true)
          catalog_item = create_service_item(create_service_category.id)
          expect(ServiceBot::ExperienceHandler::Msteams::ServiceRequest::RequestedItemFormOpen.new(params: place_request_payload(display_id: catalog_item.id)).call).to eq(access_not_present_expected_response)
        end
      end

      context 'when user has access to the catalog item' do
        it 'returns place request form without custom fields' do
          @agent.make_current
          catalog_item = create_service_item(create_service_category.id)
          expect(ServiceBot::ExperienceHandler::Msteams::ServiceRequest::RequestedItemFormOpen.new(params: place_request_payload(display_id: catalog_item.id)).call).to eq(request_item_form_expected_response(catalog_item))
        end

        it 'returns place request form with custom fields of type number, decimal and checkbox' do
          @agent.make_current
          catalog_item = create_service_item_with_custom_fields(create_service_category.id, { label_value: [:number, :decimal, :checkbox] })
          expect(ServiceBot::ExperienceHandler::Msteams::ServiceRequest::RequestedItemFormOpen.new(params: place_request_payload(display_id: catalog_item.id)).call).to eq(request_item_form_with_custom_fields_expected_response(catalog_item))
        end

        it 'it should give field label with *' do
          @agent.make_current
          catalog_item = create_service_item_with_custom_fields(create_service_category.id, { label_value: [:number, :decimal, :checkbox] })
          value = Catalog::ItemBlueprint.render_as_hash(catalog_item, { params: place_request_payload(display_id: catalog_item.id).deep_merge(teamsPayload: {}, v2_flow: false), view: :channel_form, errors: {  } })
          expect(value[:form_data][:form_fields_data][0][:label]).to eq("number *")
        end
      end

      it 'calls the freddy feedback' do
        @agent.make_current
        mocked_service_item = double('Catalog::Item', id: 1, name: 'Mocked Service Item', display_id: 1, catalog_item_url: 'https://localhost.freshservice-dev.com/catalog/items/1').as_null_object
        obj = ServiceBot::ExperienceHandler::Msteams::ServiceRequest::RequestedItemFormOpen.new(params: place_request_payload(display_id: 1, freddy_feedback: 'place_request_partial_form'))
        allow(Account).to receive_message_chain(:current, :catalog_items, :active, :visible, :find_by).with(display_id: 1).and_return(mocked_service_item)
        allow(Account.current).to receive(:features_included?).with(:custom_translations).and_return(true)
        allow(mocked_service_item).to receive(:currency_symbol).and_return('$')
        allow(mocked_service_item).to receive(:cost_for_portal).and_return(100)
        allow(Account.current).to receive(:pirate_language?).and_return(false)
        allow(ServiceBot::Freddy::Feedback).to receive(:new).and_call_original
        expect(ServiceBot::Freddy::Feedback).to receive(:new).with(
          trace_id: '1234',
          property: 'place_request_partial_form',
          params: { conversation_id: '1234', event_source: 'freshchannels::ms_teams' }
        )
        obj.send(:success_view)
      end
    end
  end
end
