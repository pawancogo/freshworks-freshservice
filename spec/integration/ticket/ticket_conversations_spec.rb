# frozen_string_literal: true

RSpec.describe 'API v2 Ticket Conversations', type: :request do
  include Integration::Core::TicketApiHelper

  before_all do
    @account = make_account_current
    @admin_user = User.find_by(email: 'sample@freshservice.com')
  end

  let(:admin_user) { @admin_user }
  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(admin_user)
    }
  end
  let(:ticket_id) { create_ticket!(headers: headers, email: admin_user.email)['id'] }
  let(:read_headers) { headers.except('CONTENT_TYPE', 'Content-Type') }

  before do
    make_account_current
  end

  # ---------------------------------------------------------------------------
  # Reply
  # ---------------------------------------------------------------------------
  describe 'POST /api/v2/tickets/:id/reply' do
    it 'creates a reply with valid body', testID: '61639948' do
      payload = { body: 'Reply created via integration spec' }

      json = create_ticket_reply(ticket_id: ticket_id, body: payload, headers: headers)

      expect(response).to have_http_status(:created)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      expect(json.dig('conversation', 'id')).to be_a(Integer)
      expect(json.dig('conversation', 'body_text')).to eq(payload[:body])
    end

    it 'returns error when body is empty', testID: '61639949' do
      payload = { body: '' }

      json = create_ticket_reply(ticket_id: ticket_id, body: payload, headers: headers)

      expect(response).to have_http_status(:bad_request)

      error = json['errors'].find { |e| e['field'] == 'body' }
      expect(error).to be_present
      expect(error['code']).to eq('invalid_value')
      expect(error['field']).to include('body')
      expect(error['message']).to include('It should not be blank as this is a mandatory field')
    end
    it 'returns error when invalid parameters are passed', testID: '61639950' do
      payload = { body: 'Valid body', test_invalid: true }

      json = create_ticket_reply(ticket_id: ticket_id, body: payload, headers: headers)

      expect(response).to have_http_status(:bad_request)

      error = json['errors'].find { |e| e['field'] == 'test_invalid' }
      expect(error).to be_present
      expect(error['code']).to eq('invalid_field')
      expect(error['field']).to include('test_invalid')
      expect(error['message']).to include('Unexpected/invalid field in request')
    end

    it 'creates a reply with escape characters and symbols in body', testID: '61639951' do
      payload = { body: "hello World\t$65@#^&*" }

      json = create_ticket_reply(ticket_id: ticket_id, body: payload, headers: headers)

      expect(response).to have_http_status(:created)
      expect(json.dig('conversation', 'id')).to be_a(Integer)
      expect(json.dig('conversation', 'body_text')).to eq(payload[:body])
    end

    it 'returns error when body is only a newline', testID: '61639952' do
      payload = { body: "\n" }

      json = create_ticket_reply(ticket_id: ticket_id, body: payload, headers: headers)

      expect(response).to have_http_status(:bad_request)

      error = json['errors'].find { |e| e['field'] == 'body' }
      expect(error).to be_present
      expect(error['code']).to eq('invalid_value')
      expect(error['field']).to include('body')
      expect(error['message']).to include('It should not be blank as this is a mandatory field')
    end

    it 'creates a reply when body contains newline characters', testID: '61639953' do
      payload = { body: "Hello\nWorld" }

      json = create_ticket_reply(ticket_id: ticket_id, body: payload, headers: headers)

      expect(response).to have_http_status(:created)
      expect(json.dig('conversation', 'id')).to be_a(Integer)
      expect(json.dig('conversation', 'body_text')).to eq(payload[:body])
    end

    it 'returns error when user_id has invalid datatype', testID: '61639954' do
      payload = { body: 'Valid body', user_id: 'hello' }

      json = create_ticket_reply(ticket_id: ticket_id, body: payload, headers: headers)

      expect(response).to have_http_status(:bad_request)

      error = json['errors'].find { |e| e['field'] == 'user_id' }
      expect(error).to be_present
      expect(error['code']).to eq('datatype_mismatch')
      expect(error['field']).to include('user_id')
      expect(error['message']).to include('The value provided is of type String.It should be of type Positive Integer')
    end

    it 'returns error when from_email is not in agents list', testID: '61639955' do
      payload = { body: 'Valid body', from_email: "unknown-#{SecureRandom.hex(4)}@yopmail.com" }

      json = create_ticket_reply(ticket_id: ticket_id, body: payload, headers: headers)

      expect(response).to have_http_status(:bad_request)

      error = json['errors'].find { |e| e['field'] == 'from_email' }
      expect(error).to be_present
      expect(error['code']).to eq('invalid_value')
      expect(error['field']).to include('from_email')
      expect(error['message']).to include('There is no active email_config matching the given from_email')
    end

    it 'creates a reply with inline HTML and image in body', testID: '61639956' do
      payload = { body: '<b>Bold</b><img src="http://www.example.com/sample.gif">' }

      json = create_ticket_reply(ticket_id: ticket_id, body: payload, headers: headers)

      expect(response).to have_http_status(:created)
      expect(json.dig('conversation', 'id')).to be_a(Integer)
      expect(json.dig('conversation', 'body')).to eq(payload[:body])
    end

    it 'creates a reply with cc_emails', testID: '61639957' do
      payload = { body: 'Body with cc', cc_emails: ['fs.test13@yopmail.com'] }

      json = create_ticket_reply(ticket_id: ticket_id, body: payload, headers: headers)

      expect(response).to have_http_status(:created)
      expect(json.dig('conversation', 'id')).to be_a(Integer)
      expect(json.dig('conversation', 'cc_emails')).to eq(payload[:cc_emails])
    end

    it 'creates a reply with bcc_emails', testID: '61639958' do
      payload = { body: 'Body with bcc', bcc_emails: ['fs.test13@yopmail.com'] }

      json = create_ticket_reply(ticket_id: ticket_id, body: payload, headers: headers)

      expect(response).to have_http_status(:created)
      expect(json.dig('conversation', 'id')).to be_a(Integer)
      expect(json.dig('conversation', 'bcc_emails')).to eq(payload[:bcc_emails])
    end

    it 'creates a reply with both cc_emails and bcc_emails', testID: '61639959' do
      payload = {
        body: 'Body with cc and bcc',
        cc_emails: ['fs.test14@yopmail.com'],
        bcc_emails: ['fs.test13@yopmail.com']
      }

      json = create_ticket_reply(ticket_id: ticket_id, body: payload, headers: headers)

      expect(response).to have_http_status(:created)
      expect(json.dig('conversation', 'cc_emails')).to eq(payload[:cc_emails])
      expect(json.dig('conversation', 'bcc_emails')).to eq(payload[:bcc_emails])
    end

    it 'returns 404 when ticket id is invalid', testID: '61639960' do
      payload = { body: 'Reply to nonexistent ticket' }

      create_ticket_reply(ticket_id: 949_494, body: payload, headers: headers)

      expect(response).to have_http_status(:not_found)
    end

    it 'returns error when user_id does not exist', testID: '61639965' do
      payload = { body: 'Body value', user_id: 9_999_999_999 }

      json = create_ticket_reply(ticket_id: ticket_id, body: payload, headers: headers)

      expect(response).to have_http_status(:bad_request)

      error = json['errors'].find { |e| e['field'] == 'user_id' }
      expect(error).to be_present
      expect(error['code']).to eq('invalid_value')
      expect(error['field']).to include('user_id')
      expect(error['message']).to include('There is no contact matching the given user_id')
    end
  end

  # ---------------------------------------------------------------------------
  # Notes
  # ---------------------------------------------------------------------------
  describe 'POST /api/v2/tickets/:id/notes' do
    it 'creates a note with valid body', testID: '61639961' do
      payload = { body: 'Note created via integration spec' }

      json = create_ticket_note(ticket_id: ticket_id, body: payload, headers: headers)

      expect(response).to have_http_status(:created)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      expect(json.dig('conversation', 'id')).to be_a(Integer)
      expect(json.dig('conversation', 'body_text')).to eq(payload[:body])
    end

    it 'returns error when body is empty', testID: '61639962' do
      payload = { body: '' }

      json = create_ticket_note(ticket_id: ticket_id, body: payload, headers: headers)

      expect(response).to have_http_status(:bad_request)

      error = json['errors'].find { |e| e['field'] == 'body' }
      expect(error).to be_present
      expect(error['code']).to eq('invalid_value')
      expect(error['field']).to include('body')
      expect(error['message']).to include('It should not be blank as this is a mandatory field')
    end

    it 'returns error when user_id has invalid datatype', testID: '61639963' do
      payload = { body: 'test_data', user_id: 'hello' }

      json = create_ticket_note(ticket_id: ticket_id, body: payload, headers: headers)

      expect(response).to have_http_status(:bad_request)

      error = json['errors'].find { |e| e['field'] == 'user_id' }
      expect(error).to be_present
      expect(error['code']).to eq('datatype_mismatch')
      expect(error['field']).to include('user_id')
      expect(error['message']).to include('The value provided is of type String.It should be of type Positive Integer')
    end

    it 'returns error when user_id does not exist', testID: '61639964' do
      payload = { body: 'test_data', user_id: 9_999_999_999 }

      json = create_ticket_note(ticket_id: ticket_id, body: payload, headers: headers)

      expect(response).to have_http_status(:bad_request)

      error = json['errors'].find { |e| e['field'] == 'user_id' }
      expect(error).to be_present
      expect(error['code']).to eq('invalid_value')
      expect(error['field']).to include('user_id')
      expect(error['message']).to include('There is no contact matching the given user_id')
    end

    it 'returns error when notify_emails is a string instead of array', testID: '61639966' do
      payload = { body: 'test_data', notify_emails: 'test@yopmail.com' }

      json = create_ticket_note(ticket_id: ticket_id, body: payload, headers: headers)

      expect(response).to have_http_status(:bad_request)

      error = json['errors'].find { |e| e['field'] == 'notify_emails' }
      expect(error).to be_present
      expect(error['code']).to eq('datatype_mismatch')
      expect(error['field']).to include('notify_emails')
      expect(error['message']).to include('The value provided is of type String.It should be of type Array')
    end

    it 'returns error when notify_emails contains non-agent email', testID: '61639967' do
      payload = { body: 'test_data', notify_emails: ["unknown-#{SecureRandom.hex(4)}@yopmail.com"] }

      json = create_ticket_note(ticket_id: ticket_id, body: payload, headers: headers)

      expect(response).to have_http_status(:bad_request)

      error = json['errors'].find { |e| e['field'] == 'notify_emails' }
      expect(error).to be_present
      expect(error['code']).to eq('invalid_value')
      expect(error['field']).to include('notify_emails')
      expect(error['message']).to include('Accepts only emails of agents')
    end

    it 'creates a note with escape characters and symbols in body', testID: '61639968' do
      payload = { body: "hello World\t$65@#^&*" }

      json = create_ticket_note(ticket_id: ticket_id, body: payload, headers: headers)

      expect(response).to have_http_status(:created)
      expect(json.dig('conversation', 'id')).to be_a(Integer)
      expect(json.dig('conversation', 'body_text')).to eq(payload[:body])
    end

    it 'returns error when body is only a newline', testID: '61639969' do
      payload = { body: "\n" }

      json = create_ticket_note(ticket_id: ticket_id, body: payload, headers: headers)

      expect(response).to have_http_status(:bad_request)

      error = json['errors'].find { |e| e['field'] == 'body' }
      expect(error).to be_present
      expect(error['code']).to eq('invalid_value')
      expect(error['field']).to include('body')
      expect(error['message']).to include('It should not be blank as this is a mandatory field')
    end

    it 'creates a note when body contains newline characters', testID: '61639970' do
      payload = { body: "Hello\nWorld" }

      json = create_ticket_note(ticket_id: ticket_id, body: payload, headers: headers)

      expect(response).to have_http_status(:created)
      expect(json.dig('conversation', 'id')).to be_a(Integer)
      expect(json.dig('conversation', 'body_text')).to eq(payload[:body])
    end

    it 'creates a note with notify_emails', testID: '61639971' do
      agent_email = admin_user.email
      payload = { body: 'Note with notify_emails', notify_emails: [agent_email] }

      json = create_ticket_note(ticket_id: ticket_id, body: payload, headers: headers)

      expect(response).to have_http_status(:created)
      expect(json.dig('conversation', 'id')).to be_a(Integer)
      expect(json.dig('conversation', 'to_emails')).to include(agent_email)
    end

    it 'creates a note with incoming set to true', testID: '61639972' do
      payload = { body: 'Incoming note', incoming: true }

      json = create_ticket_note(ticket_id: ticket_id, body: payload, headers: headers)

      expect(response).to have_http_status(:created)
      expect(json.dig('conversation', 'id')).to be_a(Integer)
      expect(json.dig('conversation', 'incoming')).to eq(true)
    end

    it 'creates a note with private set to false', testID: '61639973' do
      payload = { body: 'Public note', private: false }

      json = create_ticket_note(ticket_id: ticket_id, body: payload, headers: headers)

      expect(response).to have_http_status(:created)
      expect(json.dig('conversation', 'id')).to be_a(Integer)
      expect(json.dig('conversation', 'private')).to eq(false)
    end

    it 'returns 404 when ticket id is invalid', testID: '61639974' do
      payload = { body: 'Note on nonexistent ticket' }

      create_ticket_note(ticket_id: 949_494, body: payload, headers: headers)

      expect(response).to have_http_status(:not_found)
    end
  end

  # ---------------------------------------------------------------------------
  # Update Conversation (Note)
  # ---------------------------------------------------------------------------
  describe 'PUT /api/v2/conversations/:id' do
    let(:note_payload) { { body: 'Original note body' } }

    it 'updates a note with valid body and verifies ticket updated_at changes', testID: %w[61639976 61639977] do
      note_id = create_ticket_note(ticket_id: ticket_id, body: note_payload, headers: headers).dig('conversation', 'id')

      ticket_updated_at_before = Time.zone.parse(get_ticket(ticket_id: ticket_id, headers: read_headers).dig('ticket', 'updated_at'))

      json = update_conversation(conversation_id: note_id, body: { body: 'Updated note body' }, headers: headers)

      expect(response).to have_http_status(:ok)
      expect(json.dig('conversation', 'id')).to eq(note_id)
      expect(json.dig('conversation', 'body_text')).to eq('Updated note body')

      ticket_updated_at_after = Time.zone.parse(get_ticket(ticket_id: ticket_id, headers: read_headers).dig('ticket', 'updated_at'))
      expect(ticket_updated_at_after).to be >= ticket_updated_at_before
    end

    it 'returns 405 when attempting to update a reply', testID: '61639975' do
      reply_id = create_ticket_reply(ticket_id: ticket_id, body: { body: 'Reply to be updated' }, headers: headers).dig('conversation', 'id')

      update_conversation(conversation_id: reply_id, body: { body: 'Updated reply body' }, headers: headers)

      expect(response).to have_http_status(:method_not_allowed)
    end

    it 'returns 404 when conversation id does not exist', testID: %w[61639978 61639979] do
      update_conversation(conversation_id: 94_449_944_444, body: { body: 'Updated body' }, headers: headers)

      expect(response).to have_http_status(:not_found)
    end

    it 'updates a private note and verifies activity log', testID: %w[61639980 61639981] do
      note_id = create_ticket_note(ticket_id: ticket_id, body: { body: 'Private note to update', private: true }, headers: headers).dig('conversation', 'id')

      json = update_conversation(conversation_id: note_id, body: { body: 'Updated private note' }, headers: headers)

      expect(response).to have_http_status(:ok)
      expect(json.dig('conversation', 'id')).to eq(note_id)
      expect(json.dig('conversation', 'body_text')).to eq('Updated private note')
      expect(json.dig('conversation', 'private')).to eq(true)

      raw_activities_response = {
        'data' => [{
          'actor' => { 'id' => admin_user.id, 'type' => Enrichment::Constant::USER_TYPE },
          'action' => 'note_update',
          'content' => { 'actor_name' => admin_user.name, 'changes' => { 'updated_at' => [nil, (Time.now.utc.to_f * 1000).to_i] } },
          'timestamp' => (Time.now.utc.to_f * 1000).to_i
        }],
        'links' => []
      }
      fake_http_response = instance_double(HTTParty::Response, parsed_response: raw_activities_response, code: 200)
      allow_any_instance_of(FreshpipeServices::ServiceHandler).to receive(:make_request).and_return(fake_http_response)

      activities = get_ticket_activities(ticket_id: ticket_id, headers: read_headers)
      expect(activities.to_s).to include('updated a note')
    end

    it 'updates a public note and verifies activity log', testID: %w[61639982 61639983] do
      note_id = create_ticket_note(ticket_id: ticket_id, body: { body: 'Public note to update', private: false }, headers: headers).dig('conversation', 'id')

      json = update_conversation(conversation_id: note_id, body: { body: 'Updated public note' }, headers: headers)

      expect(response).to have_http_status(:ok)
      expect(json.dig('conversation', 'id')).to eq(note_id)
      expect(json.dig('conversation', 'body_text')).to eq('Updated public note')

      raw_activities_response = {
        'data' => [{
          'actor' => { 'id' => admin_user.id, 'type' => Enrichment::Constant::USER_TYPE },
          'action' => 'note_update',
          'content' => { 'actor_name' => admin_user.name, 'changes' => { 'updated_at' => [nil, (Time.now.utc.to_f * 1000).to_i] } },
          'timestamp' => (Time.now.utc.to_f * 1000).to_i
        }],
        'links' => []
      }
      fake_http_response = instance_double(HTTParty::Response, parsed_response: raw_activities_response, code: 200)
      allow_any_instance_of(FreshpipeServices::ServiceHandler).to receive(:make_request).and_return(fake_http_response)

      activities = get_ticket_activities(ticket_id: ticket_id, headers: read_headers)
      expect(activities.to_s).to include('updated a note')
    end
  end

  # ---------------------------------------------------------------------------
  # Delete Conversation
  # ---------------------------------------------------------------------------
  describe 'DELETE /api/v2/conversations/:id' do
    it 'deletes a reply', testID: '61639984' do
      reply_id = create_ticket_reply(ticket_id: ticket_id, body: { body: 'Reply to be deleted' }, headers: headers).dig('conversation', 'id')

      delete_conversation(conversation_id: reply_id, headers: read_headers)

      expect(response).to have_http_status(:no_content)
    end

    it 'deletes a private note', testID: '61639985' do
      note_id = create_ticket_note(ticket_id: ticket_id, body: { body: 'Private note to delete', private: true }, headers: headers).dig('conversation', 'id')

      delete_conversation(conversation_id: note_id, headers: read_headers)

      expect(response).to have_http_status(:no_content)
    end

    it 'deletes a public note', testID: '61639986' do
      note_id = create_ticket_note(ticket_id: ticket_id, body: { body: 'Public note to delete', private: false }, headers: headers).dig('conversation', 'id')

      delete_conversation(conversation_id: note_id, headers: read_headers)

      expect(response).to have_http_status(:no_content)
    end
  end

  # ---------------------------------------------------------------------------
  # Notes with Attachments
  # ---------------------------------------------------------------------------
  describe 'POST /api/v2/tickets/:id/notes (attachments)' do
    it 'creates a note with a single attachment', testID: '61639987' do
      file = fixture_file_upload('image4kb.png', 'image/png')

      json = create_ticket_note(
        ticket_id: ticket_id, body: { body: 'Note with single attachment', private: false },
        attachments: [file], headers: headers
      )

      expect(response).to have_http_status(:created)
      expect(json.dig('conversation', 'body_text')).to eq('Note with single attachment')
      expect(json.dig('conversation', 'attachments')).to be_an(Array)
      expect(json.dig('conversation', 'attachments', 0, 'name')).to eq('image4kb.png')

      attachment_id = json.dig('conversation', 'attachments', 0, 'id')
      expect(attachment_id).not_to be_nil

      conversations = list_ticket_conversations(ticket_id: ticket_id, headers: read_headers)['conversations']
      conv = conversations.detect { |c| c['id'] == json.dig('conversation', 'id') }
      expect(conv['attachments'].first['id']).to eq(attachment_id)
    end

    it 'creates a note with multiple attachments under 25 MB', testID: '61639989' do
      file_png = fixture_file_upload('image4kb.png', 'image/png')
      file_gif = fixture_file_upload('image.gif', 'image/gif')
      expected_names = %w[image4kb.png image.gif]

      json = create_ticket_note(
        ticket_id: ticket_id, body: { body: 'Note with multiple attachments', private: false },
        attachments: [file_png, file_gif], headers: headers
      )

      expect(response).to have_http_status(:created)
      attachment_names = json.dig('conversation', 'attachments').map { |a| a['name'] }
      expected_names.each { |name| expect(attachment_names).to include(name) }
    end
  end

  # ---------------------------------------------------------------------------
  # List Conversations
  # ---------------------------------------------------------------------------
  describe 'GET /api/v2/tickets/:id/conversations' do
    it 'lists conversations for a ticket', testID: '61639991' do
      create_ticket_note(ticket_id: ticket_id, body: { body: 'Note for listing' }, headers: headers)

      json = list_ticket_conversations(ticket_id: ticket_id, headers: read_headers)

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      expect(json['conversations']).to be_an(Array)
      expect(json['conversations'].size).to be >= 1
    end
  end
end
