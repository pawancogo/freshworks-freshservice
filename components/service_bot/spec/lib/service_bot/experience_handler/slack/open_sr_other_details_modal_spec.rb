# frozen_string_literal: true
require 'spec_helper'
require_relative './open_ticket_other_details_modal_payload_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Slack::OpenSrOtherDetailsModal do
  include OpenTicketOtherDetailsModalPayloadHelper
  include UsersHelper

  describe '#call' do
    context 'when only default fields is present for ticket and it is less than MAX_SLACK_MODAL_OTHER_DETAILS' do
      it 'returns view all popup without message to see all items' do
        @agent.make_current
        service_request = create_service_request_ticket
        allow(Account.current.service_requests).to receive(:find_by).and_return(service_request)
        actual_response = ServiceBot::ExperienceHandler::Slack::OpenSrOtherDetailsModal.new(params: service_request_payload(ticket_id: service_request.id)).call.deep_symbolize_keys
        expected_response = expected_payload(params: { response_type: :expected_response, ticket: service_request }).deep_symbolize_keys
        expect(actual_response[:view][:blocks].sort_by(&:to_s)).to eq(expected_response[:view][:blocks].sort_by(&:to_s))
      ensure
        service_request&.destroy
      end
    end

    context 'when number of default fields and custom fields is more than MAX_SLACK_MODAL_OTHER_DETAILS' do
      it 'returns paginated response with Next button of default fields and service catalog custom fields which is visible to requester' do
        @requester = add_new_user(@account)
        @requester.make_current
        allow_any_instance_of(Catalog::Item).to receive(:icon_url).and_return('https://sample.png')
        service_request = create_service_request_ticket_with_custom_fields
        stub_const("ServiceBot::MAX_SLACK_MODAL_OTHER_DETAILS", 4)
        allow(Account.current.service_requests).to receive(:find_by).and_return(service_request)
        expect(ServiceBot::ExperienceHandler::Slack::OpenSrOtherDetailsModal.new(params: service_request_payload(ticket_id: service_request.id)).call).to eq(expected_payload(params: { response_type: :expected_response_with_pagination_for_requester_service_request, ticket: service_request }))
      ensure
        service_request&.destroy
      end
    end

    context 'when attachments and default fields are present' do
      it 'returns attachments and default fields in view all popup' do
        @agent.make_current
        service_request = create_service_request_ticket_with_attachments
        allow_any_instance_of(Helpdesk::Attachment).to receive(:expiring_url).and_return("https://sample.com/image.gif")
        allow_any_instance_of(Helpdesk::Attachment).to receive(:name).and_return("https://sample.com/image.gif")
        allow_any_instance_of(Catalog::Item).to receive(:icon_url).and_return('https://sample.png')
        allow(Account.current.service_requests).to receive(:find_by).and_return(service_request)
        actual_response = ServiceBot::ExperienceHandler::Slack::OpenSrOtherDetailsModal.new(params: service_request_payload(ticket_id: service_request.id)).call.deep_symbolize_keys
        expected_response = expected_payload(params: { response_type: :expected_response_with_attachments_service_request, ticket: service_request }).deep_symbolize_keys
        expect(actual_response[:view][:blocks].sort_by(&:to_s)).to eq(expected_response[:view][:blocks].sort_by(&:to_s))
      ensure
        service_request&.destroy
      end
    end

    context 'when attachments default fields and custom fields are present' do
      it 'returns attachments default fields and custom fields in view all popup' do
        @agent.make_current
        service_request = create_service_request_ticket_with_attachments_and_custom_fields
        allow_any_instance_of(Helpdesk::Attachment).to receive(:expiring_url).and_return("https://sample.com/image.gif")
        allow_any_instance_of(Helpdesk::Attachment).to receive(:name).and_return("https://sample.com/image.gif")
        allow_any_instance_of(Catalog::Item).to receive(:icon_url).and_return('https://sample.png')
        allow(Account.current.service_requests).to receive(:find_by).and_return(service_request)
        actual_response = ServiceBot::ExperienceHandler::Slack::OpenSrOtherDetailsModal.new(params: service_request_payload(ticket_id: service_request.id)).call.deep_symbolize_keys
        expected_response = expected_payload(params: { response_type: :expected_response_with_attachments_and_custom_fields_service_request, ticket: service_request }).deep_symbolize_keys
        expect(actual_response[:view][:blocks].sort_by(&:to_s)).to eq(expected_response[:view][:blocks].sort_by(&:to_s))
      ensure
        service_request&.destroy
      end
    end

    context 'when view all button is pressed for deleted ticket' do
      it 'returns error message in view all popup' do
        @agent.make_current
        service_request = create_service_request_ticket
        allow(Account.current.tickets).to receive(:find_by).and_return(service_request)
        allow_any_instance_of(Helpdesk::Ticket).to receive(:deleted).and_return(true)
        expect(ServiceBot::ExperienceHandler::Slack::OpenSrOtherDetailsModal.new(params: service_request_payload(ticket_id: service_request.id)).call).to eq(expected_payload(params: { response_type: :archived_error_response}))
      ensure
        service_request&.destroy
      end
    end

    context 'when view all button is pressed for spam ticket' do
      it 'returns error message in view all popup' do
        @agent.make_current
        service_request = create_service_request_ticket
        allow(Account.current.tickets).to receive(:find_by).and_return(service_request)
        allow_any_instance_of(Helpdesk::Ticket).to receive(:spam).and_return(true)
        expect(ServiceBot::ExperienceHandler::Slack::OpenSrOtherDetailsModal.new(params: service_request_payload(ticket_id: service_request.id)).call).to eq(expected_payload(params: { response_type: :archived_error_response}))
      ensure
        service_request&.destroy
      end
    end
  end
end
