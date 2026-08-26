# frozen_string_literal: true
require 'spec_helper'
require_relative '../open_ticket_other_details_modal_payload_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Slack::Ticket::GetMoreDetails do
  include OpenTicketOtherDetailsModalPayloadHelper
  include UsersHelper
  include RolesHelper
  include WorkspaceHelper

  describe '#call' do
    context 'when only default fields is present for ticket and it is less than MAX_SLACK_MODAL_OTHER_DETAILS' do
      it 'returns view all popup without message to see all items' do
        manage_user_role = create_role(name: Faker::Name.name, privilege_list: %w(manage_tickets reply_ticket view_admin create_changes edit_changes))
        user = add_test_agent(@account, role: manage_user_role.id)
        user.make_current
        ticket = create_incident_ticket
        allow(Account.current.tickets).to receive(:find_by).and_return(ticket)
        actual_response = ServiceBot::ExperienceHandler::Slack::Ticket::GetMoreDetails.new(params: incident_payload(ticket_id: ticket.id)).call.deep_symbolize_keys
        expected_response = expected_payload(params: { response_type: :expected_response, ticket: ticket }).deep_symbolize_keys
        expect(actual_response[:view][:blocks].sort_by(&:to_s)).to eq(expected_response[:view][:blocks].sort_by(&:to_s))
      ensure
        ticket&.destroy
      end
    end

    context 'when number of default fields and custom fields is more than MAX_SLACK_MODAL_OTHER_DETAILS' do
      it 'returns paginated response with Next button' do
        @agent.make_current
        ticket = create_incident_ticket_with_custom_fields
        stub_const("ServiceBot::MAX_SLACK_MODAL_OTHER_DETAILS", 10)
        allow(Account.current.tickets).to receive(:find_by).and_return(ticket)
        expect(ServiceBot::ExperienceHandler::Slack::Ticket::GetMoreDetails.new(params: incident_payload(ticket_id: ticket.id)).call).to eq(expected_payload(params: { response_type: :expected_response_with_pagination_incident, ticket: ticket }))
      ensure
        ticket&.destroy
        @account.ticket_fields.custom_fields.destroy_all
      end
    end

    context 'when attachments and default fields are present for requester' do
      it 'returns attachments and default fields in view all popup which is visible to requester' do
        @requester = add_new_user(@account)
        @requester.make_current
        ticket = create_incident_ticket_with_attachments
        allow_any_instance_of(Helpdesk::Attachment).to receive(:expiring_url).and_return("https://sample.com/image.gif")
        allow_any_instance_of(Helpdesk::Attachment).to receive(:name).and_return("https://sample.com/image.gif")
        allow(Account.current.tickets).to receive(:find_by).and_return(ticket)
        expect(ServiceBot::ExperienceHandler::Slack::Ticket::GetMoreDetails.new(params: incident_payload(ticket_id: ticket.id)).call).to eq(expected_payload(params: { response_type: :expected_response_with_attachments_for_requester_incident, ticket: ticket }))
      ensure
        ticket&.destroy
      end
    end

    context 'when view all button is pressed for deleted ticket ' do
      it 'returns error message in view all popup' do
        @agent.make_current
        ticket = create_incident_ticket
        allow(Account.current.tickets).to receive(:find_by).and_return(ticket)
        allow_any_instance_of(Helpdesk::Ticket).to receive(:deleted).and_return(true)
        expect(ServiceBot::ExperienceHandler::Slack::Ticket::GetMoreDetails.new(params: incident_payload(ticket_id: ticket.id)).call).to eq(expected_payload(params: { response_type: :archived_error_response}))
      ensure
        ticket&.destroy
        @account.ticket_fields.custom_fields.destroy_all
      end
    end

    context 'when view all button is pressed for spam ticket ' do
      it 'returns error message in view all popup' do
        @agent.make_current
        ticket = create_incident_ticket
        allow(Account.current.tickets).to receive(:find_by).and_return(ticket)
        allow_any_instance_of(Helpdesk::Ticket).to receive(:spam).and_return(true)
        expect(ServiceBot::ExperienceHandler::Slack::Ticket::GetMoreDetails.new(params: incident_payload(ticket_id: ticket.id)).call).to eq(expected_payload(params: { response_type: :archived_error_response}))
      ensure
        ticket&.destroy
        @account.ticket_fields.custom_fields.destroy_all
      end
    end
  end
end