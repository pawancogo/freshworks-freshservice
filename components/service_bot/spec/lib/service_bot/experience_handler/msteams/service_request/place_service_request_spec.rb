# frozen_string_literal: true
require 'spec_helper'
require_relative 'payload_helper'
RSpec.describe ServiceBot::ExperienceHandler::Msteams::ServiceRequest::OpenServiceRequestForm do
  include Catalog::ItemHelper
  include PayloadHelper

  context 'when requested item does not exists' do
    it 'returns item does not exists error' do
      @agent.make_current
      expect(ServiceBot::ExperienceHandler::Msteams::ServiceRequest::OpenServiceRequestForm.new(params: place_request_payload(display_id: nil)).call).to eq(item_not_found_expected_response)
    end
  end

  context 'when user does not have access to the catalog item' do
    it 'returns access not present error' do
      add_new_user(@account).make_current
      allow_any_instance_of(ServiceBot::ExperienceHandler::Msteams::ServiceRequest::OpenServiceRequestForm).to receive(:group_visibilities_present?).and_return(true)
      catalog_item = create_service_item(create_service_category.id)
      expect(ServiceBot::ExperienceHandler::Msteams::ServiceRequest::OpenServiceRequestForm.new(params: place_request_payload(display_id: catalog_item.id, action_id: 'FS_SERVICE_BOT_MSTEAMS_PLACE_SERVICE_REQUEST_IN_DM')).call).to eq(access_not_present_expected_response)
    end
  end

  context 'when user has access to the catalog item' do
    it 'returns continue form for simple form' do
      @agent.make_current
      icon_url = 'https://sample.png'
      allow_any_instance_of(Catalog::Item).to receive(:icon_url).and_return(icon_url)
      catalog_item = create_service_item(create_service_category.id)
      expect(ServiceBot::ExperienceHandler::Msteams::ServiceRequest::OpenServiceRequestForm.new(params: place_request_payload(display_id: catalog_item.id, action_id: 'FS_SERVICE_BOT_MSTEAMS_PLACE_SERVICE_REQUEST_IN_DM')).call).to eq(continue_form_expected_response(catalog_item))
    end

    it 'returns continue form for simple form for the group scope' do
      @agent.make_current
      icon_url = 'https://sample.png'
      allow_any_instance_of(Catalog::Item).to receive(:icon_url).and_return(icon_url)
      catalog_item = create_service_item(create_service_category.id)
      expect(ServiceBot::ExperienceHandler::Msteams::ServiceRequest::OpenServiceRequestForm.new(params: place_request_payload(display_id: catalog_item.id, scope: 'GROUP', action_id: 'FS_SERVICE_BOT_MSTEAMS_PLACE_SERVICE_REQUEST_IN_GROUP')).call).to eq(continue_form_expected_response(catalog_item, action_id: 'FS_SERVICE_BOT_MSTEAMS_OPEN_REQUESTED_ITEMS_FORM_CONTINUE_IN_GROUP'))
    end

    it 'returns place request on portal form for complex form' do
      @agent.make_current
      icon_url = 'https://sample.png'
      allow_any_instance_of(Catalog::Item).to receive(:icon_url).and_return(icon_url)
      allow_any_instance_of(Catalog::Item).to receive(:va_complex_form?).and_return(true)
      catalog_item = create_service_item(create_service_category.id)
      expect(ServiceBot::ExperienceHandler::Msteams::ServiceRequest::OpenServiceRequestForm.new(params: place_request_payload(display_id: catalog_item.id, action_id: 'FS_SERVICE_BOT_MSTEAMS_PLACE_SERVICE_REQUEST_IN_DM')).call).to eq(place_request_on_portal_response(catalog_item))
    end
  end
end
