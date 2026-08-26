# frozen_string_literal: true

require 'rails_helper'
require(Rails.root.join('components/ticket/spec/helpers/ticket/archival_helper.rb'))

module Csat
  RSpec.describe TicketSrCleanupWorker, type: :worker do
    include TicketHelper
    include ::Ticket::ArchivalHelper
    include ::SurveysHelper

    let(:ticket) { create_ticket(ticket_type: TicketConstants::INCIDENT, workspace_id: Workspace.primary_workspace.display_id) }

    describe '#perform' do
      it 'executes job when survey serv calls succeed' do
        allow_any_instance_of(Proxy).to receive(:call).and_return(Faraday::Response.new(status: 200))
        ticket.survey_results.create(
          response_data: { survey_info: { survey_id: 'test_survey', response_id: 'test_response' } },
          workspace_id: ticket.workspace_id
        )
        ticket.survey_results.create(response_data: { survey_info: {} }, workspace_id: ticket.workspace_id) # should work even when there are legacy survey results
        described_class.new.perform({ account_id: ticket.account_id, workspace_id: ticket.workspace_id, ticket_id: ticket.id, current_user_id: @agent.id })
      end

      it 'executes job when survey serv calls fail' do
        allow_any_instance_of(Proxy).to receive(:call).and_return(Faraday::Response.new(status: 400))
        ticket.survey_results.create(response_data: { survey_info: { survey_id: 'test_survey', response_id: 'test_response' } }, workspace_id: ticket.workspace_id)
        described_class.new.perform({ account_id: ticket.account_id, workspace_id: ticket.workspace_id, ticket_id: ticket.id, current_user_id: @agent.id })
      end

      it 'executes and deleted survey result when workspace does not exist' do  # ws deletion scenario
        allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
        allow_any_instance_of(Proxy).to receive(:call).and_return(Faraday::Response.new(status: 200))
        ticket = create_ticket(ticket_type: TicketConstants::INCIDENT, workspace_id: 12334)
        ticket.survey_results.create(response_data: { survey_info: { survey_id: 'test_survey', response_id: 'test_response' } }, workspace_id: ticket.workspace_id)
        expect(ticket.survey_results.count).to eq(1)
        described_class.new.perform({ account_id: ticket.account_id, workspace_id: 12334, ticket_id: ticket.id, current_user_id: @agent.id })
        expect(ticket.survey_results.count).to eq(0)
      end

      it 'delete the survey result of archived tickets' do
        test_tkt = create_ticket({ ticket_type: TicketConstants::INCIDENT, status: 5 })
        create_csat_survey_result(test_tkt)
        allow_any_instance_of(Lego::ArchivedRecord).to receive(:save).and_return(true)
        allow_any_instance_of(Lego::ArchivedRecord).to receive(:id).and_return(Faker::Lorem.characters(number: 6))
        allow_any_instance_of(Proxy).to receive(:call).and_return(Faraday::Response.new(status: 200))
        archive_core = Archive::Core::Ticket.new
        association_data = archive_core.create_archive_entity_body(test_tkt)
        lego_record = archive_core.add_lego_record(test_tkt, association_data)
        allow(Lego::ArchivedRecord).to receive(:find).and_return(lego_record)
        stub_archived_lego_record(test_tkt.id)
        archived_ticket = account.archived_tickets.find_by(ticket_id: test_tkt.id)
        expect(archived_ticket.survey_results.count).to eq(1)
        described_class.new.perform({ account_id: archived_ticket.account_id, workspace_id: archived_ticket.workspace_id, ticket_id: archived_ticket.ticket_id, current_user_id: @agent.id, is_archived: true })
        expect(archived_ticket.survey_results.count).to eq(0)
      end
    end
  end
end
