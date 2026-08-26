# frozen_string_literal: true

RSpec.describe 'API Groups V2 - ESM Workspace Operations', type: :request do
  include Integration::UserManagement::AgentApiHelper
  include Integration::UserManagement::AgentGroupApiHelper
  include Integration::WorkspaceApiHelper

  before_all do
    @account = make_account_current
  end

  let(:admin_user) { @account.account_managers.first }
  let(:headers) { {} }
  let(:v2_headers) { headers.merge('Authorization' => generate_authorization_header(admin_user)) }
  let(:cookie_headers) { headers.merge('HTTP_COOKIE' => generate_cookie(admin_user)) }

  before { @account.make_current }

  after { @account.make_current }

  def restore_test_context
    @account.make_current
    ws = @account.workspaces.find_by(primary: true) || @account.workspaces.first
    ws&.make_current
  end

  def create_test_workspace
    ws = create_workspace!(headers: cookie_headers, primary: false)
    restore_test_context
    ws['id']
  end

  def create_test_agent
    agent = create_agent!(headers: cookie_headers)
    restore_test_context
    agent['id']
  end

  def agent_role_for_workspace
    @agent_role_for_workspace ||= @account.roles.find_by(name: 'SD Agent') ||
                                  @account.roles.find_by(name: 'IT Agent') ||
                                  @account.roles.where.not(id: 1).first
  end

  def map_agent_to_workspace(agent_user_id, ws_display_id)
    payload = {
      workspace_id: ws_display_id,
      roles: [{ role_id: agent_role_for_workspace.id, assignment_scope: 'entire_helpdesk' }]
    }
    put "/api/v2/agents/#{agent_user_id}/map_workspace_groups_and_roles",
        params: payload.to_json, headers: v2_headers
    raise StandardError, "Agent workspace mapping failed (#{response.status}): #{response.body}" unless response.status == 200
    restore_test_context
  end

  def create_group_in_workspace(ws_id, agent_id)
    result = create_agent_group_v2(
      name: "Group #{SecureRandom.hex(4)}",
      description: "Test group #{SecureRandom.hex(4)}",
      members: [agent_id],
      auto_ticket_assign: true,
      escalate_to: agent_id,
      unassigned_for: '30m',
      workspace_id: ws_id,
      headers: v2_headers
    )
    restore_test_context
    result&.dig('group') || raise(StandardError, "Group creation failed (#{response.status}): #{response.body}")
  end

  # ════════════════════════════════════════════════════════════════
  #  WORKSPACE-SCOPED GROUP CRUD
  # ════════════════════════════════════════════════════════════════

  describe 'workspace-scoped group lifecycle' do
    let(:ws_id) { create_test_workspace }
    let(:agent_id) { create_test_agent }

    before { map_agent_to_workspace(agent_id, ws_id) }

    describe 'POST /api/v2/groups' do
      it 'creates a group and assigns it to a workspace', testID: '61623790' do
        result = create_agent_group_v2(
          name: "Group #{SecureRandom.hex(4)}",
          members: [agent_id],
          auto_ticket_assign: true,
          escalate_to: agent_id,
          unassigned_for: '30m',
          workspace_id: ws_id,
          headers: v2_headers
        )

        expect(response).to have_http_status(:created)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        expect(result.dig('group', 'workspace_id')).to eq(ws_id)
      end
    end

    describe 'PUT /api/v2/groups/:id' do
      it 'updates a group and retains workspace_id', testID: '61623791' do
        group = create_group_in_workspace(ws_id, agent_id)
        new_name = "Updated Group #{SecureRandom.hex(4)}"

        result = update_agent_group_v2(
          agent_group_id: group['id'],
          workspace_id: ws_id,
          name: new_name,
          headers: v2_headers
        )
        restore_test_context

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        aggregate_failures do
          expect(result.dig('group', 'workspace_id')).to eq(ws_id)
          expect(result.dig('group', 'name')).to eq(new_name)
        end
      end
    end

    describe 'GET /api/v2/groups/:id' do
      it 'returns workspace_id in group view response', testID: '61623792' do
        group = create_group_in_workspace(ws_id, agent_id)

        result = get_agent_group_v2(agent_group_id: group['id'], headers: v2_headers)

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        expect(result.dig('group', 'workspace_id')).to eq(ws_id)
      end
    end

    describe 'GET /api/v2/groups?workspace_id=:id' do
      it 'lists groups filtered by workspace_id', testID: '61623793' do
        create_group_in_workspace(ws_id, agent_id)

        get '/api/v2/groups', params: { workspace_id: ws_id }, headers: v2_headers
        restore_test_context

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        json = parsed_response
        expect(json['groups']).to be_present
        expect(json['groups'].first['workspace_id']).to eq(ws_id)
      end
    end

    describe 'DELETE /api/v2/groups/:id' do
      it 'deletes a workspace group', testID: '61623794' do
        group = create_group_in_workspace(ws_id, agent_id)

        delete_agent_group_v2(agent_group_id: group['id'], headers: v2_headers)

        expect(response).to have_http_status(:no_content)
      end
    end
  end

  # ════════════════════════════════════════════════════════════════
  #  LIST DEFAULT (PRIMARY WORKSPACE ONLY)
  # ════════════════════════════════════════════════════════════════

  describe 'GET /api/v2/groups (default listing)' do
    it 'lists only primary workspace groups when no workspace_id is specified', testID: '61675254' do
      result = list_agent_groups_v2(headers: v2_headers)

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
      expect(result['groups']).to be_present
      workspace_ids = result['groups'].map { |g| g['workspace_id'] }.uniq
      expect(workspace_ids.length).to eq(1)
      expect(workspace_ids.first).to eq(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
    end
  end

  # ════════════════════════════════════════════════════════════════
  #  WORKSPACE VALIDATION ERRORS
  # ════════════════════════════════════════════════════════════════

  describe 'workspace validation errors' do
    describe 'POST /api/v2/groups' do
      it 'returns validation error for non-existent workspace_id', testID: '61623795' do
        result = create_agent_group_v2(
          name: "Group #{SecureRandom.hex(4)}",
          description: "test #{SecureRandom.hex(4)}",
          workspace_id: rand(100_000..999_999),
          headers: v2_headers
        )

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        aggregate_failures do
          expect(result['description']).to eq('Validation failed')
          ws_error = result['errors'].find { |e| e['field'] == 'workspace_id' }
          expect(ws_error).to be_present
        end
      end

      it 'returns validation error for non-accessible business_hours_id in workspace', testID: '61623796' do
        ws_id = create_test_workspace

        result = create_agent_group_v2(
          name: "Group #{SecureRandom.hex(4)}",
          description: "test #{SecureRandom.hex(4)}",
          business_hours_id: 12_312,
          workspace_id: ws_id,
          headers: v2_headers
        )

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        aggregate_failures do
          expect(result['description']).to eq('Validation failed')
          bh_error = result['errors'].find { |e| e['field'] == 'business_hours_id' }
          expect(bh_error).to be_present
        end
      end
    end

    describe 'PUT /api/v2/groups/:id' do
      it 'returns validation error when changing workspace_id of an existing group', testID: '61623797' do
        first_ws_id = create_test_workspace
        agent_id = create_test_agent
        map_agent_to_workspace(agent_id, first_ws_id)
        group = create_group_in_workspace(first_ws_id, agent_id)

        second_ws_id = create_test_workspace

        result = update_agent_group_v2(
          agent_group_id: group['id'],
          workspace_id: second_ws_id,
          name: "Updated #{SecureRandom.hex(4)}",
          headers: v2_headers
        )
        restore_test_context

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        aggregate_failures do
          expect(result['description']).to eq('Validation failed')
          ws_error = result['errors'].find { |e| e['field'] == 'workspace_id' }
          expect(ws_error).to be_present
          expect(ws_error['code']).to eq('invalid_value')
        end
      end
    end
  end

  # ════════════════════════════════════════════════════════════════
  #  AGENT-WORKSPACE MAPPING VALIDATION
  # ════════════════════════════════════════════════════════════════

  describe 'agent workspace mapping validation' do
    describe 'POST /api/v2/groups' do
      it 'returns error when creating group with agent not mapped to workspace', testID: '61669170' do
        ws_id = create_test_workspace
        unmapped_agent_id = create_test_agent

        result = create_agent_group_v2(
          name: "Group #{SecureRandom.hex(4)}",
          description: "test #{SecureRandom.hex(4)}",
          members: [unmapped_agent_id],
          workspace_id: ws_id,
          headers: v2_headers
        )

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        aggregate_failures do
          expect(result['description']).to eq('Validation failed')
          members_error = result['errors'].find { |e| e['field'] == 'members' }
          expect(members_error).to be_present
          expect(members_error['code']).to eq('invalid_value')
        end
      end
    end

    describe 'PUT /api/v2/groups/:id' do
      it 'returns error when updating group with agent not mapped to workspace', testID: '61669171' do
        ws_id = create_test_workspace

        result = create_agent_group_v2(
          name: "Group #{SecureRandom.hex(4)}",
          description: "test #{SecureRandom.hex(4)}",
          workspace_id: ws_id,
          headers: v2_headers
        )
        expect(response).to have_http_status(:created)
        group_id = result.dig('group', 'id')
        restore_test_context

        unmapped_agent_id = create_test_agent

        result = update_agent_group_v2(
          agent_group_id: group_id,
          members: [unmapped_agent_id],
          headers: v2_headers
        )
        restore_test_context

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        aggregate_failures do
          expect(result['description']).to eq('Validation failed')
          members_error = result['errors'].find { |e| e['field'] == 'members' }
          expect(members_error).to be_present
          expect(members_error['code']).to eq('invalid_value')
        end
      end
    end
  end
end
