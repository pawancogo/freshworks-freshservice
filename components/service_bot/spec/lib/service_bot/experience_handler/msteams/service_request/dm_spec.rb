# frozen_string_literal: true
require 'spec_helper'
require_relative 'payload_helper'
RSpec.describe ServiceBot::ExperienceHandler::Msteams::ServiceRequest::TicketConfirmation::Dm do
  include Catalog::ItemHelper
  include PayloadHelper
  include TicketHelper

  describe '#call' do
    it 'post ticket confirmation message' do
      @agent.make_current
      catalog_item = create_service_item(create_service_category.id)
      expect_any_instance_of(ServiceBot::Msteams::Notifications::TicketUpdateNotification).to receive(:call).once
      ServiceBot::ExperienceHandler::Msteams::ServiceRequest::TicketConfirmation::Dm.new(params: place_request_save_payload(display_id: catalog_item.id).merge({ ticket_id: create_ticket(ticket_type: 'Service Request').id })).call
    end

    context 'when chatgpt is enabled' do
      it "sends the conversational message to user" do
        @agent.make_current
        @account.main_portal.make_current
        allow_any_instance_of(ServiceBot::ExperienceHandler::Msteams::ServiceRequest::TicketConfirmation::Dm).to receive(:chatgpt_enabled?).and_return(true)
        catalog_item = create_service_item(create_service_category.id)
        expect_any_instance_of(ServiceBot::Msteams::SrCreatedMessage).to receive(:call)
        ServiceBot::ExperienceHandler::Msteams::ServiceRequest::TicketConfirmation::Dm.new(params: place_request_save_payload(display_id: catalog_item.id).merge({ ticket_id: create_ticket(ticket_type: 'Service Request').id })).call
      end
    end

    context 'when chatgpt is not enabled' do
      it 'invokes v2 ticket update notification' do
        @agent.make_current
        @account.main_portal.make_current
        allow_any_instance_of(ServiceBot::ExperienceHandler::Msteams::ServiceRequest::TicketConfirmation::Dm).to receive(:chatgpt_enabled?).and_return(false)
        expect_any_instance_of(ServiceBot::Msteams::Notifications::TicketUpdateNotification).to receive(:call).once
        catalog_item = create_service_item(create_service_category.id)
        ServiceBot::ExperienceHandler::Msteams::ServiceRequest::TicketConfirmation::Dm.new(params: place_request_save_payload(display_id: catalog_item.id).merge({ ticket_id: create_ticket(ticket_type: 'Service Request').id })).call
      end
    end
  end
end
