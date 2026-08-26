# frozen_string_literal: true

# Request coverage for agent workspace / groups / roles mapping V2 APIs, converted from
# freshservice_automation/spec/ESM/api_private/Admin/User_management/Agents/agent_map_ws_roles_groups_spec.rb
# (testIds 61621853–61621862).
#
# Endpoints: PUT /api/v2/agents/:id/map_workspace, unmap_workspace, map_workspace_groups, map_workspace_roles
RSpec.describe 'API v2 Agents — workspace, groups, and roles mapping', type: :request do
  include Integration::UserManagement::AgentApiHelper
  include Integration::UserManagement::AgentGroupApiHelper
  include Integration::WorkspaceApiHelper

  # let_it_be runs in before_all; ensure Account.current before those blocks (no @account ivar).
  before_all { make_account_current }

  let_it_be(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let_it_be(:it_agent_role) { Account.current.roles.find_by!(name: 'IT Agent') }
  let_it_be(:it_supervisor_role) { Account.current.roles.find_by!(name: 'IT Supervisor') }

  let(:headers) { {} }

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

  def workspace_payload_from_create(parsed)
    return if parsed.blank?

    parsed['workspace'] || parsed
  end

  describe 'workspace / groups / roles map APIs' do
    let(:workspace) do
      Sidekiq::Testing.fake! do
        body = create_workspace(
          headers: cookie_headers,
          name: "map-ws-#{SecureRandom.hex(4)}",
          description: 'Test Dec',
          state: 'draft',
          template_type: 'hr',
          primary: false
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
          name: "map-grp-#{SecureRandom.hex(4)}",
          description: Faker::Lorem.sentence,
          workspace_id: ws['id'],
          headers: cookie_headers
        )
        expect(response).to have_http_status(:created)
        body['group']
      end
    end

    let(:agent_email) { "map-ws-agent-#{SecureRandom.hex(6)}@yopmail.com" }

    let(:agent_user_id) do
      res = create_agent(
        email: agent_email,
        first_name: Faker::Name.first_name,
        last_name: Faker::Name.last_name,
        occasional: false,
        roles: [{ role_id: it_agent_role.id, assignment_scope: 'entire_helpdesk' }],
        headers: cookie_headers
      )
      expect(response).to have_http_status(:created)
      res['agent']['id']
    end

    it 'maps an agent to a workspace via map_workspace', testID: '61621853' do
      wid = workspace['id']
      uid = agent_user_id

      body = map_workspace(user_id: uid, headers: cookie_headers, workspace_id: wid)

      expect(response).to have_http_status(:ok)
      expect(body['agent']['email']).to eq(agent_email)
    end

    it 'maps member groups via map_workspace_groups', testID: '61621854' do
      wid = workspace['id']
      gid = group['id']
      uid = agent_user_id

      map_workspace(user_id: uid, headers: cookie_headers, workspace_id: wid)
      expect(response).to have_http_status(:ok)

      body = map_workspace_groups(
        user_id: uid,
        headers: cookie_headers,
        workspace_id: wid,
        member_of: [gid]
      )

      expect(response).to have_http_status(:ok)
      expect(body['member_of'].first['agent_group']['user_id']).to eq(uid)
      expect(body['member_of'].first['agent_group']['group_id']).to eq(gid)
      expect(body['member_of'].first['agent_group']['workspace_id']).to eq(wid)
    end

    it 'maps roles via map_workspace_roles', testID: '61621855' do
      wid = workspace['id']
      uid = agent_user_id

      map_workspace(user_id: uid, headers: cookie_headers, workspace_id: wid)
      expect(response).to have_http_status(:ok)

      body = map_workspace_roles(
        user_id: uid,
        headers: cookie_headers,
        workspace_id: wid,
        roles: [{ role_id: it_supervisor_role.id, assignment_scope: 'member_groups' }]
      )

      expect(response).to have_http_status(:ok)
      expect(body).to be_an(Array)
      expect(body.first['role_id']).to eq(it_supervisor_role.id)
      expect(body.first['scope']).to eq(User::SCOPE_MAPPING_BY_TOKEN['member_groups'])
    end

    it 'unmaps a workspace via unmap_workspace', testID: '61621856' do
      ws = Sidekiq::Testing.fake! do
        parsed = create_workspace(
          headers: cookie_headers,
          name: "unmap-ws-#{SecureRandom.hex(4)}",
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
      uid = agent_user_id
      wid = ws['id']

      map_workspace(user_id: uid, headers: cookie_headers, workspace_id: wid)
      expect(response).to have_http_status(:ok)

      unmap_workspace(user_id: uid, headers: cookie_headers, workspace_id: wid)

      expect(response).to have_http_status(:no_content)
    end

    it 'returns an error when map_workspace uses a non-existent workspace_id', testID: '61621857' do
      bogus_workspace_id = 9_999_888
      uid = agent_user_id

      map_workspace(user_id: uid, headers: cookie_headers, workspace_id: bogus_workspace_id)

      expect(response).to have_http_status(:bad_request)
      json = parse_response_body
      msg = json['message'].to_s
      expect(msg).to include(I18n.t(:'errors.messages.access_denied')).or(
        include(I18n.t(:'flash.agents.workspace_not_present'))
      )
    end

    it 'returns field errors when map_workspace_groups has an invalid group id', testID: '61621858' do
      ws = Sidekiq::Testing.fake! do
        parsed = create_workspace(
          headers: cookie_headers,
          name: "map-ws-bad-grp-#{SecureRandom.hex(4)}",
          description: 'Test Dec',
          state: 'draft',
          template_type: 'hr',
          primary: true
        )
        expect(response).to have_http_status(:success)
        workspace_payload_from_create(parsed)
      end
      wid = ws['id']
      uid = agent_user_id
      bad_group_id = rand(100_000..999_999)

      map_workspace(user_id: uid, headers: cookie_headers, workspace_id: wid)
      expect(response).to have_http_status(:ok)

      body = map_workspace_groups(
        user_id: uid,
        headers: cookie_headers,
        workspace_id: wid,
        member_of: [bad_group_id]
      )

      expect(response).to have_http_status(:bad_request)
      expect(body['errors'][0]['field']).to eq('member_of')
      expect(body['errors'][0]['message']).to eq("There are no records matching the ids: '#{bad_group_id}'")
      expect(body['errors'][0]['code']).to eq(ErrorConstants::DEFAULT_CUSTOM_CODE)
    end

    it 'returns field errors when map_workspace_roles has an invalid role id', testID: '61621859' do
      wid = workspace['id']
      uid = agent_user_id
      bad_role_id = rand(100_000..999_999)

      map_workspace(user_id: uid, headers: cookie_headers, workspace_id: wid)
      expect(response).to have_http_status(:ok)

      body = map_workspace_roles(
        user_id: uid,
        headers: cookie_headers,
        workspace_id: wid,
        roles: [{ role_id: bad_role_id, assignment_scope: 'member_groups' }]
      )

      expect(response).to have_http_status(:bad_request)
      expect(body['errors'][0]['field']).to eq('roles')
      expect(body['errors'][0]['message']).to eq("There are no records matching the ids: '#{bad_role_id}'")
      expect(body['errors'][0]['code']).to eq(ErrorConstants::DEFAULT_CUSTOM_CODE)
    end

    it 'returns field errors when map_workspace_groups omits member_of and observer_of', testID: '61621860' do
      ws = Sidekiq::Testing.fake! do
        parsed = create_workspace(
          headers: cookie_headers,
          name: "map-ws-no-grp-#{SecureRandom.hex(4)}",
          description: 'Test Dec',
          state: 'draft',
          template_type: 'hr',
          primary: true
        )
        expect(response).to have_http_status(:success)
        workspace_payload_from_create(parsed)
      end
      wid = ws['id']
      uid = agent_user_id

      map_workspace(user_id: uid, headers: cookie_headers, workspace_id: wid)
      expect(response).to have_http_status(:ok)

      body = map_workspace_groups(user_id: uid, headers: cookie_headers, workspace_id: wid)

      expect(response).to have_http_status(:bad_request)
      expect(body['errors'][0]['field']).to eq('member_or_observer')
      expect(body['errors'][0]['message']).to eq(I18n.t('errors.messages.blank'))
      expect(body['errors'][0]['code']).to eq('missing_field')
    end

    it 'returns field errors when map_workspace_roles omits roles', testID: '61621861' do
      ws = Sidekiq::Testing.fake! do
        parsed = create_workspace(
          headers: cookie_headers,
          name: "map-ws-no-roles-#{SecureRandom.hex(4)}",
          description: 'Test Dec',
          state: 'draft',
          template_type: 'hr',
          primary: true
        )
        expect(response).to have_http_status(:success)
        workspace_payload_from_create(parsed)
      end
      wid = ws['id']
      uid = agent_user_id

      map_workspace(user_id: uid, headers: cookie_headers, workspace_id: wid)
      expect(response).to have_http_status(:ok)

      body = map_workspace_roles(user_id: uid, headers: cookie_headers, workspace_id: wid)

      expect(response).to have_http_status(:bad_request)
      expect(body['errors'][0]['field']).to eq('roles')
      expect(body['errors'][0]['message']).to eq('It should be of type Array')
      expect(body['errors'][0]['code']).to eq('missing_field')
    end

    it 'returns an error when map_workspace omits workspace_id', testID: '61621862' do
      uid = agent_user_id

      body = map_workspace(user_id: uid, headers: cookie_headers)

      expect(response).to have_http_status(:bad_request)
      expect(body['message']).to eq(I18n.t(:'flash.agents.workspace_id_not_present'))
    end
  end
end
