# frozen_string_literal: true

# Integration test: Create ticket and add a private note
#
# Flow: Create ticket via API v2 → add note (private) → assert note response.
# Uses Integration::Core::TicketApiHelper only (API-level helpers). Auth via Basic
# (single_access_token) like other integration specs (e.g. ticket_automators_spec,
# contacts_spec). Pre-seeded user sample@freshservice.com is used.

RSpec.describe 'Create ticket and add note', type: :request do
  include Integration::Core::TicketApiHelper

  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) { {} }
  let(:api_headers) do
    {
      'Authorization' => generate_authorization_header(admin_user),
      'Content-Type' => 'application/json'
    }
  end
  before do
    make_account_current
    headers['HTTP_COOKIE'] = generate_cookie(admin_user)
    headers['Content-Type'] = 'application/x-www-form-urlencoded'
  end

  let(:ticket_data) do
    {
      subject: 'Integration test ticket',
      description: '<p>Ticket created for note test</p>',
      email: admin_user.email,
      status: 2,   # Open (required: 2, 3, 4, 5)
      priority: 1  # L
    }
  end

  let(:note_body) { 'This is a private note added via API.' }
  let(:edited_note_body) { 'This note was edited via API.' }

  it 'creates a ticket, adds a private note, and asserts note response', testID: '-' do
    # Create ticket → get ticket_id (display_id)
    ticket_response = create_ticket(
      subject: ticket_data[:subject],
      description: ticket_data[:description],
      email: ticket_data[:email],
      status: ticket_data[:status],
      priority: ticket_data[:priority],
      headers: api_headers
    )

    expect(response).to have_http_status(:created),
                        "ticket create failed: #{response.status} - #{response.body}"
    expect(ticket_response).to be_present
    expect(ticket_response['ticket']).to be_present,
      "expected ticket in response: #{ticket_response.inspect}"
    # API may return 'id' or 'display_id' as the ticket identifier for URLs
    ticket_id = ticket_response.dig('ticket', 'display_id') || ticket_response.dig('ticket', 'id')
    expect(ticket_id).to be_present,
      "expected ticket display_id or id in response: #{ticket_response.inspect}"

    # Add note (private)
    note_response = create_ticket_note(
      ticket_id: ticket_id,
      body: { body: note_body, private: true },
      headers: api_headers
    )

    expect(response).to have_http_status(:created)
    expect(note_response).to be_present
    expect(note_response['conversation']).to be_present

    # Assert: conversation id is numeric
    expect(note_response['conversation']['id']).to be_present
    expect(note_response['conversation']['id'].to_s).to match(/\A\d+\z/)

    # Assert: body_text equals note_body
    expect(note_response['conversation']['body_text']).to eq(note_body)

    # Assert: private is true
    expect(note_response['conversation']['private']).to eq(true)
  end

  it 'creates a ticket, adds a note, edits the note, and asserts updated content', testID: '-' do
    ticket_response = create_ticket(
      subject: ticket_data[:subject],
      description: ticket_data[:description],
      email: ticket_data[:email],
      status: ticket_data[:status],
      priority: ticket_data[:priority],
      headers: api_headers
    )
    expect(response).to have_http_status(:created)
    ticket_id = ticket_response.dig('ticket', 'display_id') || ticket_response.dig('ticket', 'id')
    expect(ticket_id).to be_present

    note_response = create_ticket_note(
      ticket_id: ticket_id,
      body: { body: note_body, private: true },
      headers: api_headers
    )
    expect(response).to have_http_status(:created)
    conversation_id = note_response.dig('conversation', 'id')
    expect(conversation_id).to be_present

    update_conversation(
      conversation_id: conversation_id,
      body: { body: edited_note_body},
      headers: api_headers
    )

    expect(response).to have_http_status(:ok)
    updated = parse_response_body
    expect(updated).to be_present
    expect(updated['conversation']).to be_present
    expect(updated['conversation']['body_text']).to eq(edited_note_body)
    expect(updated['conversation']['private']).to eq(true)
  end

  it 'creates a ticket, adds a note, deletes the note, and verifies it is gone', testID: '-' do
    ticket_response = create_ticket(
      subject: ticket_data[:subject],
      description: ticket_data[:description],
      email: ticket_data[:email],
      status: ticket_data[:status],
      priority: ticket_data[:priority],
      headers: api_headers
    )
    expect(response).to have_http_status(:created)
    ticket_id = ticket_response.dig('ticket', 'display_id') || ticket_response.dig('ticket', 'id')
    expect(ticket_id).to be_present

    note_response = create_ticket_note(
      ticket_id: ticket_id,
      body: { body: note_body, private: true },
      headers: api_headers
    )
    expect(response).to have_http_status(:created)
    conversation_id = note_response.dig('conversation', 'id')
    expect(conversation_id).to be_present

    delete_conversation(conversation_id: conversation_id, headers: api_headers)
    expect(response).to have_http_status(:no_content)

    list_ticket_conversations(ticket_id: ticket_id, headers: api_headers)
    expect(response).to have_http_status(:ok)
    conversations = parse_response_body['conversations'] || parse_response_body['conversation'] || []
    list_ids = Array(conversations).map { |c| c['id'].to_s }
    expect(list_ids).not_to include(conversation_id.to_s),
                            "expected conversation #{conversation_id} to be removed from list: #{conversations.inspect}"
  end
end
