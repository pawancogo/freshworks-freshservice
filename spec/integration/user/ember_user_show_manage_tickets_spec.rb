# frozen_string_literal: true

# Request integration spec for FS-193329 — GET /api/_/users/:id (Ember::UsersController#show)
# is reachable for agents whose role includes manage_tickets without view_contacts, matching
# config/itil_privileges.rb mapping for :"ember/user" under the manage_tickets privilege.
# Pattern: spec/integration/cmdb/asset_fields_private_api_spec.rb (populate_privileges after create_agent API).
# Run: DISABLE_SIMPLECOV=true bundle exec rspec this_file --tag type:request

RSpec.describe 'GET /api/_/users/:id (ember user show, FS-193329)', type: :request do
  include Integration::UserManagement::AgentApiHelper
  include Integration::UserManagement::AgentRoleApiHelper

  before_all do
    @account = make_account_current
  end

  before do
    @account.make_current
  end

  let(:admin_user) { User.find_by!(email: 'sample@freshservice.com') }
  let(:cookie_headers) do
    {
      'HTTP_COOKIE' => generate_cookie(admin_user),
      'Content-Type' => 'application/json',
      'ACCEPT' => 'application/json'
    }
  end

  it 'returns 200 when a manage_tickets-only agent fetches another user via the full HTTP stack', testID: '193329' do
    @account.make_current

    it_agent_role = @account.roles.find_by!(name: 'IT Agent')
    target = create_agent!(
      headers: cookie_headers,
      email: "target_#{SecureRandom.hex(4)}@freshservice.com",
      first_name: 'Target',
      roles: [{ role_id: it_agent_role.id, assignment_scope: 'entire_helpdesk' }]
    )
    target_id = target['id']

    # Full `post` in create_agent! ends the request cycle and can clear Account.current for the test process.
    @account.make_current

    priv = create_restricted_agent(
      privilege_list: %w[manage_tickets edit_ticket_properties],
      cookie_headers: cookie_headers
    )
    priv_user = User.find(priv['id'])
    @account.make_current
    priv_user.populate_privileges

    get "/api/_/users/#{target_id}",
        headers: {
          'ACCEPT' => 'application/json',
          'Authorization' => generate_authorization_header(priv_user)
        }

    expect(response).to have_http_status(:ok)
    expect(response.content_type).to include('application/json')
    json = JSON.parse(response.body)
    expect(json.dig('user', 'id')).to eq(target_id)
    expect(json.dig('user', 'primary_email')).to be_present
  end
end
