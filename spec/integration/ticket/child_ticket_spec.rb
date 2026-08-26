# frozen_string_literal: true

RSpec.describe 'API v2 Child Tickets', type: :request do
  include Integration::Core::TicketApiHelper

  before_all do
    @account = make_account_current
    @admin_user = User.find_by(email: 'sample@freshservice.com')
    @account.features.priority_matrix.destroy
  end

  let(:admin_user) { @admin_user }
  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(admin_user)
    }
  end

  before do
    make_account_current
  end

  # ---------------------------------------------------------------------------
  # Create Child Ticket
  # ---------------------------------------------------------------------------
  describe 'POST /api/v2/tickets/:id/create_child_ticket' do
    let(:parent_ticket_id) do
      create_ticket!(headers: headers, email: admin_user.email)['id']
    end

    it 'creates a child ticket with valid attributes', testID: '61640093' do
      payload = {
        subject: "Child ticket #{SecureRandom.hex(4)}",
        description: '<div>Test child ticket</div>',
        source: 3,
        priority: 3,
        status: 3,
        impact: 3,
        urgency: 3,
        email: admin_user.email
      }

      create_child_ticket(ticket_id: parent_ticket_id, body: payload, headers: headers)

      expect(response).to have_http_status(:created)
      expect(response.content_type).to eq('application/json; charset=utf-8')

      json = JSON.parse(response.body)
      expect(json.dig('ticket', 'id')).to be_present
      expect(json.dig('ticket', 'subject')).to eq(payload[:subject])
      expect(json.dig('ticket', 'priority')).to eq(payload[:priority])
      expect(json.dig('ticket', 'status')).to eq(payload[:status])
      expect(json.dig('ticket', 'source')).to eq(payload[:source])
    end

    it 'returns 403 when parent ticket is deleted', testID: '61640096' do
      deleted_ticket = create_ticket!(headers: headers, email: admin_user.email)
      delete_ticket(ticket_id: deleted_ticket['id'], headers: headers)

      payload = {
        subject: "Child on deleted #{SecureRandom.hex(4)}",
        description: '<div>Should fail</div>',
        source: 3,
        priority: 3,
        status: 3,
        email: admin_user.email
      }

      create_child_ticket(ticket_id: deleted_ticket['id'], body: payload, headers: headers)

      expect(response).to have_http_status(:forbidden)

      json = JSON.parse(response.body)
      expect(json['code']).to eq('invalid_parent_ticket')
      expect(json['message']).to eq("There is no valid ticket which corresponds to the given id: #{deleted_ticket['id']}")
    end

    it 'returns 403 when parent ticket is spammed', testID: '61640097' do
      spammed_ticket = create_ticket!(headers: headers, email: admin_user.email)
      mark_ticket_spam(ticket_id: spammed_ticket['id'], headers: headers)

      payload = {
        subject: "Child on spam #{SecureRandom.hex(4)}",
        description: '<div>Should fail</div>',
        source: 3,
        priority: 3,
        status: 3,
        email: admin_user.email
      }

      create_child_ticket(ticket_id: spammed_ticket['id'], body: payload, headers: headers)

      expect(response).to have_http_status(:forbidden)

      json = JSON.parse(response.body)
      expect(json['code']).to eq('invalid_parent_ticket')
      expect(json['message']).to eq("There is no valid ticket which corresponds to the given id: #{spammed_ticket['id']}")
    end

    it 'does not allow child ticket creation on another child ticket', testID: '61640098' do
      parent = create_ticket!(headers: headers, email: admin_user.email)

      first_payload = {
        subject: "Child ticket #{SecureRandom.hex(4)}",
        description: '<div>Test ticket</div>',
        source: 3,
        priority: 3,
        status: 3,
        email: admin_user.email
      }

      create_child_ticket(ticket_id: parent['id'], body: first_payload, headers: headers)
      child_id = JSON.parse(response.body).dig('ticket', 'id')

      second_payload = {
        subject: "Child ticket2 #{SecureRandom.hex(4)}",
        description: '<div>Test ticket</div>',
        source: 3,
        priority: 3,
        status: 3,
        email: admin_user.email
      }

      create_child_ticket(ticket_id: child_id, body: second_payload, headers: headers)

      expect(response).to have_http_status(:forbidden)
      json = JSON.parse(response.body)
      expect(json['code']).to eq('parent_ticket_is_child')
      expect(json['message']).to eq('Nesting of a child ticket under another child ticket is not allowed')
    end

    it 'allows creating multiple child tickets on the same parent', testID: '61640099' do
      payload1 = {
        subject: "First child #{SecureRandom.hex(4)}",
        description: '<div>First child ticket</div>',
        source: 3,
        priority: 3,
        status: 3,
        email: admin_user.email
      }

      create_child_ticket(ticket_id: parent_ticket_id, body: payload1, headers: headers)
      expect(response).to have_http_status(:created)
      first_child_id = JSON.parse(response.body).dig('ticket', 'id')
      expect(first_child_id).to be_present

      payload2 = {
        subject: "Second child #{SecureRandom.hex(4)}",
        description: '<div>Second child ticket</div>',
        source: 3,
        priority: 3,
        status: 3,
        email: admin_user.email
      }

      create_child_ticket(ticket_id: parent_ticket_id, body: payload2, headers: headers)
      expect(response).to have_http_status(:created)
      second_child_id = JSON.parse(response.body).dig('ticket', 'id')
      expect(second_child_id).to be_present
      expect(second_child_id).not_to eq(first_child_id)
    end

    it 'returns 400 when workspace_id is invalid', testID: '61681486' do
      payload = {
        subject: "Child invalid ws #{SecureRandom.hex(4)}",
        description: '<div>Invalid workspace</div>',
        source: 3,
        priority: 3,
        status: 3,
        email: admin_user.email,
        workspace_id: 999_999
      }

      create_child_ticket(ticket_id: parent_ticket_id, body: payload, headers: headers)

      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['description']).to eq('Validation failed')
      workspace_error = json['errors'].find { |e| e['field'] == 'workspace' }
      expect(workspace_error).to be_present
      expect(workspace_error['code']).to eq('invalid_value')
    end
  end
end
