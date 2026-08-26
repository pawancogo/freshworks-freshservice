# frozen_string_literal: true
require 'spec_helper'
require_relative 'payload_helper'
RSpec.describe ServiceBot::ExperienceHandler::Msteams::ServiceRequest::SubmitRequestedItemsForm do
  include Catalog::ItemHelper
  include PayloadHelper

  describe '#call' do
    context 'when requested item does not exists' do
      it 'returns item does not exists error' do
        allow_any_instance_of(ServiceBot::Services::SrPlaceOrder).to receive(:execute).and_return(false)
        @agent.make_current
        ServiceBot::ExperienceHandler::Msteams::ServiceRequest::SubmitRequestedItemsForm.new(params: place_request_save_payload(display_id: 5)).call
      end

      context 'when user has access to the catalog item' do
        it 'calls requested item form when required fields are not present' do
          @agent.make_current
          catalog_item = create_service_item(create_service_category.id)
          expect_any_instance_of(ServiceBot::ExperienceHandler::Msteams::ServiceRequest::RequestedItemFormOpen).to receive(:call).once
          ServiceBot::ExperienceHandler::Msteams::ServiceRequest::SubmitRequestedItemsForm.new(params: place_request_payload(display_id: catalog_item.id)).call
        end

        it 'returns place request on portal form for complex form' do
          @agent.make_current
          catalog_item = create_service_item(create_service_category.id)
          allow_any_instance_of(ServiceBot::Services::SrPlaceOrder).to receive(:execute).and_return(false)
          expect(ServiceBot::ExperienceHandler::Msteams::ServiceRequest::SubmitRequestedItemsForm.new(params: place_request_save_payload(display_id: catalog_item.id)).call).to eq(item_not_saved_expected_response)
        end
      end
    end
    context 'when place request is successful' do
      it 'should send ticket conformation popup' do
        @agent.make_current
        catalog_item = create_service_item(create_service_category.id)
        expect(ServiceBot::ExperienceHandler::Msteams::ServiceRequest::SubmitRequestedItemsForm.new(params: place_request_save_payload(display_id: catalog_item.id)).call).to eq(ticket_confirmation_popup_template)
      end
    end
  end
end
