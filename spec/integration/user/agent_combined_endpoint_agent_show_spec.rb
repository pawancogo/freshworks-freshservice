# frozen_string_literal: true

# Request coverage for PUT /api/v2/agents/:id/map_workspace_groups_and_roles (agent show combined
# workspace / groups / roles mapping), converted from
# freshservice_automation/spec/ESM/api_private/Admin/User_management/Agents/agent_combined_endpoint_agent_show_spec.rb
# (testIds 61623193–61623197).
RSpec.describe 'API v2 Agents — map workspace groups and roles (combined endpoint)', type: :request do
  include Integration::UserManagement::AgentApiHelper
  include Integration::UserManagement::AgentGroupApiHelper
  include Integration::WorkspaceApiHelper

  # let_it_be runs in before_all; ensure Account.current before those blocks (no @account ivar).
  before_all { make_account_current }

  let_it_be(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let_it_be(:it_agent_role) { Account.current.roles.find_by!(name: 'IT Agent') }
  let_it_be(:it_supervisor_role) { Account.current.roles.find_by!(name: 'IT Supervisor') }

  # Required by integration_spec_helper before hook (default JSON headers).
  let(:headers) { {} }

  # Private (_) and public v2 calls: cookie session plus API key authorization (v2 map returns 403 without it).
  let(:cookie_headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'HTTP_COOKIE' => generate_cookie(admin_user),
      # Test auth header only (API user key); not a repository secret.
      'Authorization' => generate_authorization_header(admin_user) # pragma: allowlist secret
    }
  end

  before { make_account_current }

  describe 'PUT /api/v2/agents/:id/map_workspace_groups_and_roles' do
    # Workspace create JSON is either { "workspace" => {...} } or a flat workspace object at root.
    def workspace_payload_from_create(parsed)
      return if parsed.blank?

      parsed['workspace'] || parsed
    end

    let(:workspace) do
      Sidekiq::Testing.fake! do
        body = create_workspace(
          headers: cookie_headers,
          name: "agent-map-ws-#{SecureRandom.hex(4)}",
          description: 'Test Dec',
          state: 'draft',
          template_type: 'hr',
          primary: true
        )
        expect(response).to have_http_status(:success)
        workspace_payload_from_create(body).tap do |wk|
          expect(wk).to be_a(Hash)
          expect(wk['id']).to be_present
        end
      end
    end

    let(:group) do
      ws = workspace
      Sidekiq::Testing.fake! do
        body = create_agent_group(
          name: "grp-#{SecureRandom.hex(4)}",
          description: Faker::Lorem.sentence,
          workspace_id: ws['id'],
          headers: cookie_headers
        )
        expect(response).to have_http_status(:created)
        body['group']
      end
    end

    let(:agent_user_id) do
      res = create_agent(
        email: "map-agent-#{SecureRandom.hex(6)}@yopmail.com",
        first_name: Faker::Name.first_name,
        last_name: Faker::Name.last_name,
        occasional: false,
        roles: [{ role_id: it_agent_role.id, assignment_scope: 'entire_helpdesk' }],
        headers: cookie_headers
      )
      expect(response).to have_http_status(:created)
      res['agent']['id']
    end

    it 'maps workspace, member groups, and roles for the agent', testID: '61623193' do
      wid = workspace['id']
      gid = group['id']
      uid = agent_user_id

      map_workspace_groups_and_roles(
        user_id: uid,
        headers: cookie_headers,
        workspace_id: wid,
        member_of: [gid],
        roles: [{ role_id: it_supervisor_role.id, assignment_scope: 'member_groups' }]
      )

      expect(response).to have_http_status(:ok)
      body = parse_response_body
      expect(body['roles_info'][0]['role_id']).to eq(it_supervisor_role.id)
      expect(body['member_of'][0]['agent_group']['workspace_id']).to eq(wid)
      expect(body['member_of'][0]['agent_group']['group_id']).to eq(gid)
    end

    it 'returns an error when workspace_id does not exist', testID: '61623194' do
      bogus_workspace_id = rand(100..999)
      map_workspace_groups_and_roles(
        user_id: agent_user_id,
        headers: cookie_headers,
        workspace_id: bogus_workspace_id
      )

      expect(response).to have_http_status(:bad_request)
      json = parse_response_body
      expect(json['message']).to include(I18n.t(:'flash.agents.workspace_not_present'))
    end

    it 'returns field errors when member_of contains an invalid group id', testID: '61623195' do
      ws2 = Sidekiq::Testing.fake! do
        parsed = create_workspace(
          headers: cookie_headers,
          name: "agent-map-ws2-#{SecureRandom.hex(4)}",
          description: 'Test Dec',
          state: 'draft',
          template_type: 'hr',
          primary: true
        )
        expect(response).to have_http_status(:success)
        workspace_payload_from_create(parsed).tap do |wk|
          expect(wk).to be_a(Hash)
          expect(wk['id']).to be_present
        end
      end

      bad_group_id = rand(100_000..999_999)
      map_workspace_groups_and_roles(
        user_id: agent_user_id,
        headers: cookie_headers,
        workspace_id: ws2['id'],
        member_of: [bad_group_id]
      )

      expect(response).to have_http_status(:bad_request)
      json = parse_response_body
      expect(json['errors'][0]['field']).to eq('member_of')
      expect(json['errors'][0]['message']).to eq("There are no records matching the ids: '#{bad_group_id}'")
      expect(json['errors'][0]['code']).to eq(ErrorConstants::DEFAULT_CUSTOM_CODE)
    end

    it 'returns field errors when roles contains an invalid role id', testID: '61623196' do
      wid = workspace['id']
      bad_role_id = rand(100_000..999_999)
      map_workspace_groups_and_roles(
        user_id: agent_user_id,
        headers: cookie_headers,
        workspace_id: wid,
        roles: [{ role_id: bad_role_id, assignment_scope: 'member_groups' }]
      )

      expect(response).to have_http_status(:bad_request)
      json = parse_response_body
      expect(json['errors'][0]['field']).to eq('roles')
      expect(json['errors'][0]['message']).to eq("There are no records matching the ids: '#{bad_role_id}'")
      expect(json['errors'][0]['code']).to eq(ErrorConstants::DEFAULT_CUSTOM_CODE)
    end

    it 'returns an error when workspace_id is omitted', testID: '61623197' do
      map_workspace_groups_and_roles(
        user_id: agent_user_id,
        headers: cookie_headers
      )

      expect(response).to have_http_status(:bad_request)
      json = parse_response_body
      expect(json['message']).to eq(I18n.t(:'flash.agents.workspace_id_not_present'))
    end
  end
end
