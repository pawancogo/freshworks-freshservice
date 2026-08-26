# frozen_string_literal: true

DUMMY_PASSWORD = 'dummy-password'

RSpec.describe 'API Auth Check', type: :request do
  include Integration::UserManagement::AgentApiHelper
  include Integration::Core::TicketApiHelper
  include Integration::Admin::AdminRolesHelper

  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json'
    }
  end
  let(:auth_headers) { headers.merge('HTTP_COOKIE' => generate_cookie(admin_user)) }

  # Stub auth config: block email/password basic auth but allow API key auth
  # (simulates account settings for ESM auth check tests)
  before do
    allow(Account.current).to receive(:disable_user_pass_api_auth?).and_return(true)
    allow(Account.current).to receive(:disabled_v2_api_basic_auth?).and_return(false)
  end

  # -- BASIC AUTH WITH USERNAME AND PASSWORD --
  describe 'basic auth using username and password' do
    it 'blocks access to public v2 endpoints', testID: '61649258' do
      agent = create_agent!(headers: auth_headers, api_key_enabled: true)
      # DUMMY_PASSWORD is intentional: we assert policy rejection (403), not credential validation (401).
      # The agent is created via API and has no password; we verify email/password auth is blocked regardless.
      email_password_auth = ActionController::HttpAuthentication::Basic.encode_credentials(
        agent['email'], DUMMY_PASSWORD
      )

      create_ticket(
        email: 'test@yopmail.com',
        subject: "Testing #{SecureRandom.hex(4)}",
        status: 2,
        priority: 2,
        description: 'New ticket via APIV2',
        headers: { 'Authorization' => email_password_auth }
      )

      expect(response).to have_http_status(:forbidden)
      expect(parsed_response['code']).to eq('access_denied')
      expect(parsed_response['message']).to eq('You are not authorized to perform this action.')
    end

    it 'allows access to private API endpoints via cookie', testID: '61649259' do
      save_ticket_personalised_columns(columns: { requester: 1, ticket_subject: 2, display_id: 3 }, headers: auth_headers)

      expect(response).to have_http_status(:ok)
    end

    it 'allows access to admin web endpoints via cookie', testID: '61649260' do
      role_name = "TestRole_#{SecureRandom.hex(4)}"
      create_admin_role(
        name: role_name,
        description: 'Auth check test',
        modules_scope: { tickets_scope: 2 },
        privilege_list: %w[manage_tickets reply_ticket edit_note_own],
        headers: auth_headers
      )

      expect(response.status).to be < 400
      # Redirect responses may include path in body or Location header
      expect(response.body.to_s + response.headers['Location'].to_s).to include('admin/roles')
    end
  end

  # -- BASIC AUTH WITH API KEY --
  describe 'basic auth using api key' do
    it 'allows access to public v2 endpoints', testID: '61649262' do
      api_key_auth = generate_authorization_header(admin_user)
      subject_text = "Testing #{SecureRandom.hex(4)}"

      create_ticket(
        email: 'test@yopmail.com',
        subject: subject_text,
        status: 2,
        priority: 2,
        description: 'New ticket via APIV2',
        headers: { 'Authorization' => api_key_auth }
      )

      expect(response).to have_http_status(:created)
      expect(parsed_response.dig('ticket', 'subject')).to eq(subject_text)
    end

    it 'allows access to private API endpoints via cookie', testID: '61649263' do
      save_ticket_personalised_columns(columns: { requester: 1, ticket_subject: 2, display_id: 2 }, headers: auth_headers)

      expect(response).to have_http_status(:ok)
    end

    it 'allows access to admin web endpoints via cookie', testID: '61649264' do
      role_name = "TestRole_#{SecureRandom.hex(4)}"
      create_admin_role(
        name: role_name,
        description: 'Auth check test',
        modules_scope: { tickets_scope: 2 },
        privilege_list: %w[manage_tickets reply_ticket edit_note_own],
        headers: auth_headers
      )

      expect(response.status).to be < 400
      # Redirect responses may include path in body or Location header
      expect(response.body.to_s + response.headers['Location'].to_s).to include('admin/roles')
    end
  end
end
