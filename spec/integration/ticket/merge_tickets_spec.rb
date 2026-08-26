# frozen_string_literal: true

require 'integration_spec_helper'

# Request spec for API v2 merge tickets - Part 1: Basic Operations
# Converted from freshservice_automation/spec/ESM/API_V2/Tickets/merge_tickets_spec.rb
RSpec.describe 'API v2 Merge Tickets - Basic Operations', type: :request do
  include Integration::Core::TicketApiHelper
  include Integration::UserManagement::AgentApiHelper
  include Integration::UserManagement::RequesterApiHelper

  before_all do
    @account = make_account_current
    @agent_user = @account.users.find_by!(email: 'sample@freshservice.com')
  end

  let(:agent_user) { @agent_user }

  # Public v2 API headers (Basic Auth)
  let(:headers) { json_api_headers(agent_user, host: @account.full_domain) }

  let(:target_ticket) do
    create_ticket!(headers: headers, email: agent_user.email, subject: "Target #{SecureRandom.hex(4)}")
  end

  let(:source_ticket1) do
    create_ticket!(headers: headers, email: agent_user.email, subject: "Source1 #{SecureRandom.hex(4)}")
  end

  let(:source_ticket2) do
    create_ticket!(headers: headers, email: agent_user.email, subject: "Source2 #{SecureRandom.hex(4)}")
  end

  before do
    @account.make_current
    host! @account.full_domain
  end

  after do
    Sidekiq::Worker.clear_all
  end

  describe 'POST /api/v2/merge-tickets' do
    it 'merges two tickets successfully', testID: '61654512' do
      Sidekiq::Testing.inline! do
        json = merge_tickets(target_id: target_ticket['id'],
                             source_ids: [source_ticket1['id']],
                             headers: headers)

        expect(response).to have_http_status(:ok)
        expect(json['status']).to include(source_ticket1['id'].to_s)
        expect(json['status']).to include(target_ticket['id'].to_s)
      end
    end

    it 'adds default merge notes to primary and secondary tickets', testID: '61654513' do
      Sidekiq::Testing.inline! do
        merge_tickets(target_id: target_ticket['id'],
                      source_ids: [source_ticket1['id']],
                      headers: headers)
      end
      expect(response).to have_http_status(:ok)

      # Verify merge notes on primary ticket (1 merge note + 1 system note)
      primary_data = list_ticket_conversations(ticket_id: target_ticket['id'], headers: headers)
      expect(primary_data.dig('meta', 'count')).to eq(2)
    end

    it 'merges more than two tickets (3 source tickets)', testID: '61654514' do
      Sidekiq::Testing.inline! do
        json = merge_tickets(target_id: target_ticket['id'],
                             source_ids: [source_ticket1['id'], source_ticket2['id']],
                             headers: headers)

        expect(response).to have_http_status(:ok)
        expect(json['status']).to include(source_ticket1['id'].to_s)
        expect(json['status']).to include(source_ticket2['id'].to_s)
        expect(json['status']).to include(target_ticket['id'].to_s)
      end
    end

    it 'adds default merge notes to primary and secondary tickets when merging 3+ tickets', testID: '61654515' do
      Sidekiq::Testing.inline! do
        merge_tickets(target_id: target_ticket['id'],
                      source_ids: [source_ticket1['id'], source_ticket2['id']],
                      headers: headers)
      end
      expect(response).to have_http_status(:ok)

      # Verify primary ticket has merge notes (one for each source + system note)
      primary_data = list_ticket_conversations(ticket_id: target_ticket['id'], headers: headers)
      expect(primary_data.dig('meta', 'count')).to eq(3)
    end

    it 'returns 400 when merging more than 99 source tickets', testID: '61654516' do
      source_ids = (1..100).to_a

      json = merge_tickets(target_id: target_ticket['id'],
                           source_ids: source_ids,
                           headers: headers)

      expect(response).to have_http_status(:bad_request)
      expect(json['errors']).to be_an(Array)
      error = json['errors'].find { |e| e['field'] == 'source_ticket_ids' }
      expect(error).to be_present
      expect(error['message']).to eq('max_ticket_count_limit_exceeded')
      expect(error['code']).to eq('invalid_value')
    end

    it 'returns 400 for invalid ticket IDs', testID: '61654519' do
      invalid_id = non_existent_ticket_id
      json = merge_tickets(target_id: invalid_id,
                           source_ids: [invalid_id + 1],
                           headers: headers)

      expect(response).to have_http_status(:bad_request)
      expect(json['errors']).to be_an(Array)
      target_error = json['errors'].find { |e| e['field'] == 'target_tickets' }
      source_error = json['errors'].find { |e| e['field'] == 'source_tickets' }
      expect(target_error).to be_present
      expect(source_error).to be_present
      expect(target_error['code']).to eq('invalid_value')
      expect(source_error['code']).to eq('invalid_value')
    end

    it 'preserves conversations (reply, private note, public note) when merging', testID: '61654517' do
      reply_body = 'Body_value'
      notes_body = 'Private note addition'
      public_note_body = 'public note addition'

      create_ticket_reply(ticket_id: source_ticket1['id'], body: { body: reply_body }, headers: headers)
      expect(response).to have_http_status(:created)

      create_ticket_note(ticket_id: source_ticket1['id'], body: { body: notes_body }, headers: headers)
      expect(response).to have_http_status(:created)

      create_ticket_note(ticket_id: source_ticket1['id'], body: { body: public_note_body, private: false }, headers: headers)
      expect(response).to have_http_status(:created)

      Sidekiq::Testing.inline! do
        merge_tickets(target_id: target_ticket['id'],
                      source_ids: [source_ticket1['id']],
                      headers: headers)
      end
      expect(response).to have_http_status(:ok)

      conversations_data = list_ticket_conversations(ticket_id: target_ticket['id'], headers: headers)
      expect(response).to have_http_status(:ok)
      conversations = conversations_data['conversations'] || []

      reply_conv = conversations.find { |c| c['body_text'] == reply_body }
      private_conv = conversations.find { |c| c['body_text'] == notes_body }
      public_conv = conversations.find { |c| c['body_text'] == public_note_body }

      expect(reply_conv).to be_present
      expect(reply_conv['private']).to eq(false)
      expect(private_conv).to be_present
      expect(private_conv['private']).to eq(true)
      expect(public_conv).to be_present
      expect(public_conv['private']).to eq(false)
    end
  end
end
