# frozen_string_literal: true

require_relative '../../spec_helper'

module Ticket
  RSpec.describe MergeTicketsController, type: :controller, v2_controller: true do
    routes { Ticket::Engine.routes }
    include(::Ticket::TicketsTestHelper)
    include ControllerTestHelper
    include ClientHelper

    before do
      setup
      stub_private_api
      allow_any_instance_of(Portal).to receive(:validate_cert_request_needed?).and_return(false)
      allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
      allow_any_instance_of(Client).to receive(:create_or_update_workspace_at_fid).and_return(true)
    end

    let(:target_ticket) { create_ticket }
    let(:source_tickets) do
      tickets = []
      2.times do
        tickets << create_ticket
      end
      tickets
    end

    describe 'POST #complete_merge' do
      context 'copilot analytics for merge tickets' do
        before do
          allow_any_instance_of(described_class).to receive(:handle_merge)
        end

        it 'should send copilot analytics and user has copilot abilities' do
          allow_any_instance_of(User).to receive(:copilot_abilities_role?).and_return(true)
          params = construct_complete_merge_params(source_tickets.first, target_ticket)
          @agent.make_current

          expect(Freddy::CopilotReportsGenerate).to receive(:new).with(
            params: hash_including(
              action: 'merge_tickets',
              context_type: 'similar_incident_suggester',
              ticket_id: target_ticket.display_id,
              user_id: @agent.id
            )
          ).and_return(double(call: nil))

          post :complete_merge, params
          expect(response).to have_http_status(:ok)
        end

        it 'should not send copilot analytics when user does not have copilot abilities' do
          allow_any_instance_of(User).to receive(:copilot_abilities_role?).and_return(false)
          params = construct_complete_merge_params(source_tickets.first, target_ticket)

          expect(Freddy::CopilotReportsGenerate).not_to receive(:new)

          post :complete_merge, params
          expect(response).to have_http_status(:ok)
        end
      end
    end

    private

    def construct_complete_merge_params(source_ticket, target_ticket)
      { params: ({ target: ({ ticket_id: target_ticket.display_id, note: ("Ticket with id #{source_ticket.display_id} is merged into this ticket."), is_private: true }), source: ({ ticket_ids: ([source_ticket.display_id]), note: ("This ticket is closed and merged into ticket #{target_ticket.display_id}"), is_private: true }) }), format: :json }
    end
  end
end
