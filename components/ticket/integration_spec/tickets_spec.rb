# frozen_string_literal: true

# Integration test for the Ticket Merge API endpoint
# Tests the POST /api/v2/merge-tickets endpoint which merges multiple tickets
# into a single target ticket, closing source tickets and preserving data
RSpec.describe 'API Ticket Merge', type: :request do
  # Setup account context before any let statements
  before_all do
    make_account_current # Set the current account context
  end

  # Test data setup
  let(:agent_user) { create(:user_agent) } # Agent user with merge permissions
  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(agent_user)
    }
  end

  after do
    Sidekiq::Worker.clear_all
  end

  # Ticket instances for merge testing
  let(:target_ticket)  { create(:ticket, requester: agent_user) } # The ticket that will receive merged data
  let(:source_ticket1) { create(:ticket, requester: agent_user) } # First source ticket to be merged
  let(:source_ticket2) { create(:ticket, requester: agent_user) } # Second source ticket to be merged
  # Test suite for the ticket merge endpoint
  describe 'POST /api/v2/merge-tickets' do
    # Test case: Successful ticket merge operation
    it 'merges two tickets into the target successfully', testID: 'FR-XXXX' do
      # Prepare merge payload with target and source ticket IDs
      payload = {
        target: { ticket_id: target_ticket.display_id },
        source: { ticket_ids: [source_ticket1.display_id, source_ticket2.display_id] }
      }

      # Execute merge operation with Sidekiq inline processing
      Sidekiq::Testing.inline! do
        post '/api/v2/merge-tickets', params: payload.to_json, headers: headers
      end

      # Verify successful API response
      expect(response).to have_http_status(:ok) # 200 OK status
      expect(response.content_type).to eq('application/json; charset=utf-8') # Correct content type

      # Validate response includes merged ticket ids in status message
      json = JSON.parse(response.body)
      expect(json['status']).to include(source_ticket1.display_id.to_s) # Source ticket 1 ID in response
      expect(json['status']).to include(source_ticket2.display_id.to_s) # Source ticket 2 ID in response
      expect(json['status']).to include(target_ticket.display_id.to_s) # Target ticket ID in response

      # Validate source tickets are closed after merge
      expect(source_ticket1.reload.status).to eq(Ticket::TicketField::TicketStatus::CLOSED) # Source 1 closed
      expect(source_ticket2.reload.status).to eq(Ticket::TicketField::TicketStatus::CLOSED) # Source 2 closed

      # Validate target note mentions merged ticket ids
      last_target_note = target_ticket.reload.notes.last # Get the most recent note
      expect(last_target_note.full_text).to include(source_ticket1.display_id.to_s) # Note mentions source 1
      expect(last_target_note.full_text).to include(source_ticket2.display_id.to_s) # Note mentions source 2
    end
  end
end
