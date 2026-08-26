# frozen_string_literal: true

# Ticket-details requester pane loads the reporting manager via GET /api/_/users/:id
# (Ember::UsersController#show). FS-193329 allows manage_tickets agents without view_contacts
# to call that endpoint so the manager name is not blank on ticket details.
#
# FreshRelease: TC-61828036, TC-61828037
# Run: DISABLE_SIMPLECOV=true bundle exec rspec this_file --tag type:request

# Mirrors esm_tickets_details_requester_info_spec.rb custom role (no view_contacts).
def manage_tickets_role_privileges_without_view_contacts
  %w[
    manage_tickets
    forward_ticket
    edit_conversation
    edit_time_entries
    edit_ticket_properties
    edit_note
    reply_ticket
    view_time_entries
    manage_ticket_tasks
  ]
end

RSpec.describe 'GET /api/_/users/:id (ticket requester reporting manager)', type: :request do
  include Integration::UserManagement::AgentApiHelper
  include Integration::UserManagement::AgentRoleApiHelper
  include Integration::UserManagement::RequesterApiHelper
  include Integration::Core::TicketApiHelper

  before_all do
    @account = make_account_current
  end

  before do
    @account.make_current
  end

  let_it_be(:admin_user) { User.find_by!(email: 'sample@freshservice.com') }
  let_it_be(:it_agent_role) { @account.roles.find_by!(name: 'IT Agent') }

  let(:v2_headers) do
    {
      'Authorization' => generate_authorization_header(admin_user),
      'Content-Type' => 'application/json',
      'ACCEPT' => 'application/json'
    }
  end

  let(:cookie_headers) do
    {
      'HTTP_COOKIE' => generate_cookie(admin_user),
      'Content-Type' => 'application/json',
      'ACCEPT' => 'application/json'
    }
  end

  def restore_test_context
    @account.make_current
  end

  def fetch_ember_user!(user_id:, actor:)
    get "/api/_/users/#{user_id}",
        headers: {
          'ACCEPT' => 'application/json',
          'Authorization' => generate_authorization_header(actor)
        }
    expect(response).to have_http_status(:ok)
    JSON.parse(response.body)
  end

  def create_reporting_manager_agent
    restore_test_context
    create_agent!(
      headers: cookie_headers,
      first_name: "RmMgr#{SecureRandom.hex(2)}",
      last_name: 'Leader',
      email: "rm_mgr_#{SecureRandom.hex(4)}@example.com",
      roles: [{ role_id: it_agent_role.id, assignment_scope: 'entire_helpdesk' }]
    )
  end

  def create_requester_with_reporting_manager(manager_id)
    restore_test_context
    create_requester_v2!(
      headers: v2_headers,
      first_name: "RmReq#{SecureRandom.hex(2)}",
      primary_email: "rm_req_#{SecureRandom.hex(4)}@example.com",
      reporting_manager_id: manager_id
    )
  end

  def build_reporting_manager_ticket_fixture
    manager = create_reporting_manager_agent
    requester = create_requester_with_reporting_manager(manager['id'])
    restore_test_context
    ticket = create_ticket!(
      headers: v2_headers,
      email: requester['primary_email'],
      subject: "Reporting manager visibility #{SecureRandom.hex(4)}",
      description: 'Reporting manager on requester pane'
    )

    {
      manager_id: manager['id'],
      manager_user: User.find_by!(id: manager['id'], account_id: @account.id),
      requester_id: requester['id'],
      ticket_id: ticket['id']
    }
  end

  def create_manage_tickets_only_agent
    restore_test_context
    priv = create_restricted_agent(
      privilege_list: manage_tickets_role_privileges_without_view_contacts,
      cookie_headers: cookie_headers
    )
    restore_test_context
    priv_user = User.find_by!(id: priv['id'], account_id: @account.id)
    priv_user.populate_privileges
    priv_user
  end

  it 'returns reporting manager name for manage_tickets agent without view_contacts (TC-61828036)',
     testID: '61828036' do
    fixture = build_reporting_manager_ticket_fixture
    agent = create_manage_tickets_only_agent

    requester_json = fetch_ember_user!(user_id: fixture[:requester_id], actor: agent)
    expect(requester_json.dig('user', 'reporting_manager_id')).to eq(fixture[:manager_id])

    manager_json = fetch_ember_user!(user_id: fixture[:manager_id], actor: agent)
    aggregate_failures do
      expect(manager_json.dig('user', 'id')).to eq(fixture[:manager_id])
      expect(manager_json.dig('user', 'name')).to eq(fixture[:manager_user].name)
      expect(manager_json.dig('user', 'primary_email')).to eq(fixture[:manager_user].email)
    end

    admin_manager_json = fetch_ember_user!(user_id: fixture[:manager_id], actor: admin_user)
    expect(admin_manager_json.dig('user', 'name')).to eq(fixture[:manager_user].name)
  end

  it 'keeps reporting manager visible for account admin and constrained agent (TC-61828037)',
     testID: '61828037' do
    fixture = build_reporting_manager_ticket_fixture
    agent = create_manage_tickets_only_agent

    admin_json = fetch_ember_user!(user_id: fixture[:manager_id], actor: admin_user)
    agent_json = fetch_ember_user!(user_id: fixture[:manager_id], actor: agent)

    aggregate_failures do
      expect(admin_json.dig('user', 'name')).to eq(fixture[:manager_user].name)
      expect(agent_json.dig('user', 'name')).to eq(fixture[:manager_user].name)
      expect(admin_json.dig('user', 'id')).to eq(fixture[:manager_id])
      expect(agent_json.dig('user', 'id')).to eq(fixture[:manager_id])
    end
  end
end
