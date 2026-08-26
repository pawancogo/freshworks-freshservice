# frozen_string_literal: true
require 'spec_helper'
require_relative 'payload_helper'
RSpec.describe ServiceBot::ExperienceHandler::Msteams::ServiceRequest::TicketConfirmation::Group do
  include Catalog::ItemHelper
  include PayloadHelper
  include TicketHelper

  describe '#call' do
    it 'sends helpdesk ticket to the user' do
      @agent.make_current
      catalog_item = create_service_item(create_service_category.id)
      expect_any_instance_of(ServiceBot::Msteams::Notifications::TicketUpdateNotification).to receive(:call).once
      ServiceBot::ExperienceHandler::Msteams::ServiceRequest::TicketConfirmation::Group.new(params: place_request_save_payload(display_id: catalog_item.id).merge({ ticket_id: create_ticket(ticket_type: 'Service Request').id }).merge({ channel_context: { channel_type: 'ms_teams' } })).call
    end

    it 'post ticket create reference message' do
      @agent.make_current
      catalog_item = create_service_item(create_service_category.id)
      ticket = create_ticket(ticket_type: 'Service Request')
      place_request_grp = ServiceBot::ExperienceHandler::Msteams::ServiceRequest::TicketConfirmation::Group.new(params: place_request_save_payload(display_id: catalog_item.id).merge({ ticket_id: ticket.id }).merge({ channel_context: { channel_type: 'ms_teams' } }))
      expect(place_request_grp.send(:ticket_confirmation_reference_group)).to eq(ticket_reference_payload(ticket))
    end

    context 'when ticket is created successfully' do
      context 'when conversational support is disabled' do
        it 'invokes v2 ticket update notification' do
          @agent.make_current
          @account.main_portal.make_current
          ticket = create_ticket(ticket_type: 'Service Request')
          params = { message: "Your request has been created. Here's the ticket for your reference.", ticket: ticket, user_email: 'developer@435mzr.onmicrosoft.com', ext_conversation_id: nil, ext_conversation_type: nil }
          expect(ServiceBot::Msteams::Notifications::TicketUpdateNotification).to receive(:new).with(params).and_return(double('TicketUpdateNotification', call: 'success'))
          catalog_item = create_service_item(create_service_category.id)
          ServiceBot::ExperienceHandler::Msteams::ServiceRequest::TicketConfirmation::Group.new(params: place_request_save_payload(display_id: catalog_item.id).merge({ ticket_id: ticket.id })).call
        end
      end

      context 'when conversational support is enabled' do
        it 'sends the conversational message to the channel' do
          @agent.make_current
          @account.main_portal.make_current
          allow_any_instance_of(Account).to receive(:conversational_support_in_msteams_channel?).and_return(true)
          allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
          allow_any_instance_of(Account).to receive(:servicebot_chatgpt?).and_return(true)
          ticket = create_ticket(ticket_type: 'Service Request')
          params = { message: "Your request has been created. Here's the ticket for your reference.", ticket: ticket, item_name: 'sample item', group_id: 123, channel_thread_id: "a:1_rp_dmwMU4QfRUbZ8_y0fmfTWFuPcn84wYZSVPCctfMYSNnumqFNg5-PPqtB8fqK7cSo9qPYwB-zFoxijpAUo2BYszgw59XDbme16zaEfd78wxVTKnM6Ah03STDiBIUy", ext_conversation_id: nil, ext_conversation_type: nil }
          catalog_item = create_service_item(create_service_category.id, { name: 'sample item' })
          expect(ServiceBot::Msteams::SrCreatedMessage).to receive(:new).with(params: params).and_return(double('SrCreatedMessage', call: "success"))
          ServiceBot::ExperienceHandler::Msteams::ServiceRequest::TicketConfirmation::Group.new(params: place_request_save_payload(display_id: catalog_item.id).merge({ ticket_id: ticket.id })).call
        end
      end
    end
  end
end
