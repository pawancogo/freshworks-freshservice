# frozen_string_literal: true
require 'spec_helper'

describe Helpdesk::MlSimilarTicketSuggestion do
  include PushToCentralHelper
  include TicketHelper
  describe '#call' do

    context 'when freddy suggested similar_tickets' do
      it 'sends similar_ticket_suggestion payload to central' do
        ticket = create_ticket
        ticket1 = create_ticket
        ticket1.status = 4
        ticket1.save
        ticket2 = create_ticket
        ml_response = {
          resolved_similar_tickets: [
            { ticket_id: ticket1.id, score: 0.8 }
          ],
          unresolved_similar_tickets: [
            { ticket_id: ticket.id, score: 0.95 },
            { ticket_id: ticket2.id, score: 0.85 }
          ]
        }
        acl_applied = { resolved: [ticket1.display_id], unresolved: [ticket2.display_id]}
        @agent.make_current
        Sidekiq::Worker.clear_all
        Helpdesk::MlSimilarTicketSuggestion.new({ml_response: ml_response, acl_applied: acl_applied, ticket_id: ticket.id, current_user_id: @agent.id}).call
        central_payload = central_v2_payload('similar_ticket_suggestion')[:payload]
        expect(central_payload[:model_properties][:suggested_tickets]).to eq({resolved:[ticket1.id], unresolved:[ticket2.id]})
        expect(central_payload[:model_properties][:acl_applied_tickets]).to eq({resolved:[ticket1.id], unresolved:[ticket2.id]})
      end
    end

    context 'when ticket is invalid' do
      it 'should not send similar_ticket_suggestion payload to central' do
        Sidekiq::Worker.clear_all
        Helpdesk::MlSimilarTicketSuggestion.new({ml_response: {}, acl_applied: {}, ticket_id: -1, current_user_id: @agent.id}).call
        expect(FreshPipe.jobs).to eq([])
      end
    end
  end
end
