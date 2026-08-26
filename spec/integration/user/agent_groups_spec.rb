# frozen_string_literal: true

# Integration tests for Agent Group API endpoints
#
# Validates agent group CRUD operations and agent membership management
# through both the private and public v2 APIs. Agents are created on
# the fly via the private agent API and then assigned to groups.

RSpec.describe 'API Agent Groups', type: :request do
  include Integration::UserManagement::AgentApiHelper
  include Integration::UserManagement::AgentGroupApiHelper

  let(:user) { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) { {} }
  let(:auth_headers) { headers.merge('HTTP_COOKIE' => generate_cookie(user)) }

  # ════════════════════════════════════════════════════════════════
  #  PRIVATE API — CREATE
  # ════════════════════════════════════════════════════════════════

  describe 'POST /api/_/groups' do
    it 'creates an agent group with a member', testID: '-' do
      agent = create_agent!(headers: auth_headers)

      create_agent_group(
        name: "Integration Group #{SecureRandom.hex(4)}",
        description: 'Created via integration test',
        members: [agent['id']],
        headers: auth_headers
      )

      expect(response).to have_http_status(:created)
      group = JSON.parse(response.body)['group']
      expect(group['name']).to be_present
      expect(group['description']).to eq('Created via integration test')
      expect(group['members']).to include(agent['id'])
    end

    it 'returns 400 when name is missing', testID: '-' do
      post '/api/_/groups', params: { description: 'No name' }.to_json, headers: auth_headers

      expect(response).to have_http_status(:bad_request)
    end

    it 'returns 403 without authentication', testID: '-' do
      headers['HTTP_COOKIE'] = nil
      post '/api/_/groups', params: { name: 'Unauth' }.to_json, headers: headers

      expect(response).to have_http_status(:forbidden)
    end
  end

  # ════════════════════════════════════════════════════════════════
  #  PRIVATE API — LIST
  # ════════════════════════════════════════════════════════════════

  describe 'GET /api/_/groups' do
    it 'lists agent groups', testID: '-' do
      create_agent_group!(headers: auth_headers)

      list_agent_groups(headers: auth_headers)

      expect(response).to have_http_status(:ok)
      groups = JSON.parse(response.body)['groups']
      expect(groups).to be_an(Array)
      expect(groups.size).to be > 0
    end

    it 'returns 403 without authentication', testID: '-' do
      headers['HTTP_COOKIE'] = nil
      get '/api/_/groups', headers: headers

      expect(response).to have_http_status(:forbidden)
    end
  end

  # ════════════════════════════════════════════════════════════════
  #  PRIVATE API — VIEW
  # ════════════════════════════════════════════════════════════════

  describe 'GET /api/_/groups/:id' do
    it 'retrieves a single agent group', testID: '-' do
      group = create_agent_group!(headers: auth_headers)

      get_agent_group(id: group['id'], headers: auth_headers)

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)['group']
      expect(json['id']).to eq(group['id'])
      expect(json['name']).to eq(group['name'])
    end

    it 'returns 404 for non-existent group', testID: '-' do
      get '/api/_/groups/999999999', headers: auth_headers

      expect(response).to have_http_status(:not_found)
    end
  end

  # ════════════════════════════════════════════════════════════════
  #  PRIVATE API — UPDATE (PUT)
  # ════════════════════════════════════════════════════════════════

  describe 'PUT /api/_/groups/:id' do
    it 'updates group name and description', testID: '-' do
      group = create_agent_group!(headers: auth_headers)

      update_agent_group(
        id: group['id'],
        name: 'Updated Name',
        description: 'Updated description',
        headers: auth_headers
      )

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)['group']
      expect(json['name']).to eq('Updated Name')
      expect(json['description']).to eq('Updated description')
    end

    it 'adds an agent as member via update', testID: '-' do
      group = create_agent_group!(headers: auth_headers)
      agent = create_agent!(headers: auth_headers)

      update_agent_group(
        id: group['id'],
        members: [agent['id']],
        headers: auth_headers
      )

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)['group']
      expect(json['members']).to include(agent['id'])
    end
  end

  # ════════════════════════════════════════════════════════════════
  #  PRIVATE API — UPDATE (PATCH)
  # ════════════════════════════════════════════════════════════════

  describe 'PATCH /api/_/groups/:id' do
    it 'partially updates a group', testID: '-' do
      group = create_agent_group!(headers: auth_headers)

      patch_agent_group(
        id: group['id'],
        description: 'Patched description',
        headers: auth_headers
      )

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)['group']
      expect(json['description']).to eq('Patched description')
      expect(json['name']).to eq(group['name'])
    end
  end

  # ════════════════════════════════════════════════════════════════
  #  PRIVATE API — DELETE
  # ════════════════════════════════════════════════════════════════

  describe 'DELETE /api/_/groups/:id' do
    it 'deletes an agent group', testID: '-' do
      group = create_agent_group!(headers: auth_headers)

      delete_agent_group(id: group['id'], headers: auth_headers)

      expect(response).to have_http_status(:ok).or have_http_status(:no_content)

      get_agent_group(id: group['id'], headers: auth_headers)
      expect(response).to have_http_status(:not_found)
    end
  end

  # ════════════════════════════════════════════════════════════════
  #  PRIVATE API — AGENTS IN GROUP
  # ════════════════════════════════════════════════════════════════

  describe 'GET /api/_/groups/:id/agents' do
    it 'lists agent IDs in a group', testID: '-' do
      agent = create_agent!(headers: auth_headers)
      group = create_agent_group!(headers: auth_headers, members: [agent['id']])

      list_agent_group_agents(id: group['id'], headers: auth_headers)

      expect(response).to have_http_status(:ok)
    end
  end

  describe 'GET /api/_/groups/:id/agents_with_details' do
    it 'lists agents with details in a group', testID: '-' do
      agent = create_agent!(headers: auth_headers)
      group = create_agent_group!(headers: auth_headers, members: [agent['id']])

      list_agent_group_agents_with_details(id: group['id'], headers: auth_headers)

      expect(response).to have_http_status(:ok)
    end
  end

  # ════════════════════════════════════════════════════════════════
  #  PRIVATE API — AUTOCOMPLETE
  # ════════════════════════════════════════════════════════════════

  describe 'GET /api/_/groups/autocomplete' do
    it 'searches agent groups by name', testID: '-' do
      group = create_agent_group!(headers: auth_headers, name: "SearchableGroup#{SecureRandom.hex(4)}")

      search_agent_groups(search: group['name'], headers: auth_headers)

      expect(response).to have_http_status(:ok)
    end
  end

  # ════════════════════════════════════════════════════════════════
  #  PRIVATE API — LEADERS (requires secret_groups feature)
  # ════════════════════════════════════════════════════════════════

  describe 'agent group leaders' do

    context 'with secret_groups feature enabled' do
      it 'creates a restricted group with leaders and members', testID: '-' do
        @agent1 = create_agent!(headers: auth_headers)
        @agent2 = create_agent!(headers: auth_headers)

        make_account_current do |account|
          account.define_singleton_method(:msp_enabled?) { true }
          enable_feature(:secret_groups)
        end

        create_agent_group(
          name: "Leaders Group #{SecureRandom.hex(4)}",
          members: [@agent1['id'], @agent2['id']],
          leaders: [@agent2['id']],
          restricted: true,
          headers: auth_headers
        )

        expect(response).to have_http_status(:created)
        group = JSON.parse(response.body)['group']
        expect(group['members']).to include(@agent1['id'])
        expect(group['leaders']).to include(@agent2['id'])
        expect(group['restricted']).to be true
      end

      it 'creates a group with a leader who is not a member', testID: '-' do
        @agent1 = create_agent!(headers: auth_headers)
        @agent2 = create_agent!(headers: auth_headers)

        make_account_current do |account|
          account.define_singleton_method(:msp_enabled?) { true }
          enable_feature(:secret_groups)
        end

        create_agent_group(
          name: "Leader Not Member #{SecureRandom.hex(4)}",
          members: [@agent1['id']],
          leaders: [@agent2['id']],
          headers: auth_headers
        )

        expect(response).to have_http_status(:bad_request)
      end

      it 'creates a non-restricted group with leaders', testID: '-' do
        @agent1 = create_agent!(headers: auth_headers)
        @agent2 = create_agent!(headers: auth_headers)

        make_account_current do |account|
          account.define_singleton_method(:msp_enabled?) { true }
          enable_feature(:secret_groups)
        end

        create_agent_group(
          name: "Non-Restricted #{SecureRandom.hex(4)}",
          members: [@agent1['id']],
          leaders: [@agent2['id']],
          restricted: false,
          headers: auth_headers
        )

        expect(response).to have_http_status(:bad_request)
      end

      it 'creates a group with leaders but no explicit members', testID: '-' do
        @agent1 = create_agent!(headers: auth_headers)

        make_account_current do |account|
          account.define_singleton_method(:msp_enabled?) { true }
          enable_feature(:secret_groups)
        end

        create_agent_group(
          name: "Leaders Only #{SecureRandom.hex(4)}",
          leaders: [@agent1['id']],
          headers: auth_headers
        )

        expect(response).to have_http_status(:bad_request)
      end
    end

    context 'without secret_groups feature' do
      it 'returns 400 when leaders attribute is sent', testID: '-' do
        @agent1 = create_agent!(headers: auth_headers)
        make_account_current { disable_feature(:secret_groups) }

        create_agent_group(
          name: "No Feature Group #{SecureRandom.hex(4)}",
          leaders: [@agent1['id']],
          headers: auth_headers
        )

        expect(response).to have_http_status(:bad_request)
        json = JSON.parse(response.body)
        error_messages = json['errors'] || json['error'] || json['message']
        expect(error_messages).to be_present
      end

      it 'returns 400 when restricted attribute is sent', testID: '-' do
        make_account_current { disable_feature(:secret_groups) }

        create_agent_group(
          name: "No Restricted #{SecureRandom.hex(4)}",
          restricted: true,
          headers: auth_headers
        )

        expect(response).to have_http_status(:bad_request)
        json = JSON.parse(response.body)
        error_messages = json['errors'] || json['error'] || json['message']
        expect(error_messages).to be_present
      end

      it 'returns 400 when approval_required attribute is sent', testID: '-' do
        make_account_current { disable_feature(:secret_groups) }

        create_agent_group(
          name: "No Approval #{SecureRandom.hex(4)}",
          approval_required: true,
          headers: auth_headers
        )

        expect(response).to have_http_status(:bad_request)
        json = JSON.parse(response.body)
        error_messages = json['errors'] || json['error'] || json['message']
        expect(error_messages).to be_present
      end
    end
  end

  # ════════════════════════════════════════════════════════════════
  #  PUBLIC API (v2) — CREATE
  # ════════════════════════════════════════════════════════════════

  describe 'POST /api/v2/groups' do
    it 'creates an agent group via public API', testID: '-' do
      headers['Authorization'] = generate_authorization_header(user)
      agent = create_agent!(headers: auth_headers)

      create_agent_group_v2(
        name: "V2 Group #{SecureRandom.hex(4)}",
        description: 'Created via v2 API',
        agent_ids: [agent['id']],
        headers: headers
      )

      expect(response).to have_http_status(:created)
      group = JSON.parse(response.body)['group']
      expect(group['name']).to be_present
      expect(group['description']).to eq('Created via v2 API')
    end
  end

  # ════════════════════════════════════════════════════════════════
  #  PUBLIC API (v2) — LIST
  # ════════════════════════════════════════════════════════════════

  describe 'GET /api/v2/groups' do
    it 'lists agent groups via public API', testID: '-' do
      headers['Authorization'] = generate_authorization_header(user)
      create_agent_group!(headers: auth_headers)

      list_agent_groups_v2(headers: headers)

      expect(response).to have_http_status(:ok)
      groups = JSON.parse(response.body)['groups']
      expect(groups).to be_an(Array)
      expect(groups.size).to be > 0
    end
  end

  # ════════════════════════════════════════════════════════════════
  #  PUBLIC API (v2) — VIEW
  # ════════════════════════════════════════════════════════════════

  describe 'GET /api/v2/groups/:id' do
    it 'retrieves a single agent group via public API', testID: '-' do
      headers['Authorization'] = generate_authorization_header(user)
      group = create_agent_group!(headers: auth_headers)

      get_agent_group_v2(agent_group_id: group['id'], headers: headers)

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)['group']
      expect(json['id']).to eq(group['id'])
    end
  end

  # ════════════════════════════════════════════════════════════════
  #  PUBLIC API (v2) — UPDATE
  # ════════════════════════════════════════════════════════════════

  describe 'PUT /api/v2/groups/:id' do
    it 'updates an agent group via public API', testID: '-' do
      headers['Authorization'] = generate_authorization_header(user)
      group = create_agent_group!(headers: auth_headers)

      update_agent_group_v2(
        agent_group_id: group['id'],
        name: 'V2 Updated Name',
        description: 'V2 Updated description',
        headers: headers
      )

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)['group']
      expect(json['name']).to eq('V2 Updated Name')
      expect(json['description']).to eq('V2 Updated description')
    end
  end

  # ════════════════════════════════════════════════════════════════
  #  PUBLIC API (v2) — DELETE
  # ════════════════════════════════════════════════════════════════

  describe 'DELETE /api/v2/groups/:id' do
    it 'deletes an agent group via public API', testID: '-' do
      headers['Authorization'] = generate_authorization_header(user)
      group = create_agent_group!(headers: auth_headers)

      delete_agent_group_v2(agent_group_id: group['id'], headers: headers)

      expect(response).to have_http_status(:ok).or have_http_status(:no_content)

      get_agent_group_v2(agent_group_id: group['id'], headers: headers)
      expect(response).to have_http_status(:not_found)
    end
  end

  # ════════════════════════════════════════════════════════════════
  #  MEMBERSHIP MANAGEMENT
  # ════════════════════════════════════════════════════════════════

  describe 'agent membership lifecycle' do
    it 'adds and removes agents from a group', testID: '-' do
      agent1 = create_agent!(headers: auth_headers)
      agent2 = create_agent!(headers: auth_headers)
      group = create_agent_group!(headers: auth_headers, members: [agent1['id']])

      update_agent_group(
        id: group['id'],
        members: [agent1['id'], agent2['id']],
        headers: auth_headers
      )

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)['group']
      expect(json['members']).to include(agent1['id'], agent2['id'])

      update_agent_group(
        id: group['id'],
        members: [agent2['id']],
        headers: auth_headers
      )

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)['group']
      expect(json['members']).to include(agent2['id'])
      expect(json['members']).not_to include(agent1['id'])
    end
  end
end
