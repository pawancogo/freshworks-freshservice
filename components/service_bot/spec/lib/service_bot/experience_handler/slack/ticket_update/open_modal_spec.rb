# frozen_string_literal: true
require 'spec_helper'
require_relative './ticket_update_expected_payload_helper.rb'
require_relative './ticket_update_payload_params_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Slack::TicketUpdate::OpenModal do
  include TicketHelper
  include TicketUpdatePayloadParamsHelper
  include TicketUpdateExpectedPayloadHelper

  before do
    @agent.make_current
  end

  describe '#call' do
    context 'when update property button of  ticket is clicked' do
      it 'opens update property form template' do
        ticket = create_ticket
        open_update_ticket_form = ServiceBot::ExperienceHandler::Slack::TicketUpdate::OpenModal.new(params: open_update_form_params({ticket: ticket})).call
        expected_template = expected_open_update_form({subject: ticket.subject, description: ticket.description&.truncate(200), initial_status_id: ticket.status, initial_priority_id: ticket.priority, initial_status_value: Account.current.ticket_statuses.find_by(status_id: ticket.status).name, initial_priority_value: TicketConstants::PRIORITY_NAMES_BY_KEY[ticket.priority].capitalize})
        expect(open_update_ticket_form[:view]['blocks']).to eq(expected_template)
      end
    end

    context 'when update property button of ticket with status and priority is clicked'  do
      it 'opens update property form template' do
        ticket = create_ticket({status: ::Ticket::TicketField::TicketStatus::OPEN, priority: Helpdesk::Ticket::PRIORITY_KEYS_BY_TOKEN[:low]})
        open_update_ticket_form = ServiceBot::ExperienceHandler::Slack::TicketUpdate::OpenModal.new(params: open_update_form_params({ticket: ticket})).call
        expected_template = expected_open_update_form({subject: ticket.subject, description: ticket.description&.truncate(200), initial_status_id: ticket.status, initial_priority_id: ticket.priority, initial_status_value: Account.current.ticket_statuses.find_by(status_id: ticket.status).name, initial_priority_value: TicketConstants::PRIORITY_NAMES_BY_KEY[ticket.priority].capitalize})
        expect(open_update_ticket_form[:view]['blocks']).to eq(expected_template)
      end
    end
  end
end
