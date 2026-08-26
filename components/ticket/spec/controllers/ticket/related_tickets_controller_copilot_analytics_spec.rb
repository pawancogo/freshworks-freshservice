# frozen_string_literal: true

require_relative '../../spec_helper'

module Ticket
  RSpec.describe RelatedTicketsController, type: :controller, v2_controller: true do
    routes { Ticket::Engine.routes }
    include(::TicketHelper)
    include(::WorkspaceHelper)
    include ControllerTestHelper

    before do
      setup
      stub_private_api
      @ticket = create_ticket
      allow_any_instance_of(::Search::V2::QueryHandler).to receive(:query_results).and_return([@ticket])
    end

    context 'copilot analytics for associate_child_tickets' do
      it 'should send copilot analytics and user has copilot abilities' do
        allow_any_instance_of(User).to receive(:copilot_abilities_role?).and_return(true)
        parent_ticket = create_related_ticket({}, true)
        @agent.make_current

        expect(Freddy::CopilotReportsGenerate).to receive(:new).with(
          params: hash_including(
            action: 'associate_child_tickets',
            context_type: 'similar_incident_suggester',
            ticket_id: parent_ticket.display_id,
            user_id: @agent.id
          )
        ).and_return(double(call: nil))

        post(:associate_child_tickets, controller_params(id: parent_ticket.display_id, ticket_ids: ([@ticket.display_id])))
        assert_response(200)
      end

      it 'should not send copilot analytics when user does not have copilot abilities' do
        allow_any_instance_of(User).to receive(:copilot_abilities_role?).and_return(false)
        parent_ticket = create_related_ticket({}, true)

        expect(Freddy::CopilotReportsGenerate).not_to receive(:new)

        post(:associate_child_tickets, controller_params(id: parent_ticket.display_id, ticket_ids: ([@ticket.display_id])))
        assert_response(200)
      end
    end
  end
end
