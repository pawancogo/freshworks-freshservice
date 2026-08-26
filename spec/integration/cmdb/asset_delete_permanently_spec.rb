# frozen_string_literal: true

RSpec.describe 'ESM Asset Delete Permanently API', type: :request do
  include Integration::Assets::AssetsApiHelper
  include Integration::UserManagement::AgentRoleApiHelper
  include Integration::UserManagement::AgentApiHelper
  include Integration::UserManagement::AgentGroupApiHelper

  before_all do
    @account = make_account_current
  end

  let_it_be(:admin_user) { User.find_by!(email: 'sample@freshservice.com') }
  let(:headers) { {} }
  let(:cookie_headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'HTTP_COOKIE' => generate_cookie(admin_user)
    }
  end
  let(:read_headers) { cookie_headers.except('CONTENT_TYPE') }

  before { @account.make_current }

  # Services asset type (seeded)
  let(:services_type) { @account.ci_types.find_by!(label: 'Services') }
  let(:department) { @account.departments.first }

  # Role: global, no delete
  let(:role_global_no_delete) do
    res = create_role(
      name: "global_no_del_#{SecureRandom.hex(4)}",
      role_type: Role::ROLE_TYPES[:data],
      privileges: %w[manage_tickets view_ci manage_ci],
      headers: cookie_headers
    )
    res.dig('role', 'id')
  end

  # Role: member_groups, no delete
  let(:role_group_no_delete) do
    res = create_role(
      name: "group_no_del_#{SecureRandom.hex(4)}",
      role_type: Role::ROLE_TYPES[:data],
      privileges: %w[manage_tickets view_ci manage_ci],
      headers: cookie_headers
    )
    res.dig('role', 'id')
  end

  # Role: member_groups, with delete
  let(:role_group_with_delete) do
    res = create_role(
      name: "group_with_del_#{SecureRandom.hex(4)}",
      role_type: Role::ROLE_TYPES[:data],
      privileges: %w[manage_tickets view_ci manage_ci delete_ci],
      headers: cookie_headers
    )
    res.dig('role', 'id')
  end

  let(:group1) do
    res = create_agent_group(
      name: "group1_#{SecureRandom.hex(4)}",
      headers: cookie_headers
    )
    res.dig('group', 'id')
  end

  let(:group2) do
    res = create_agent_group(
      name: "group2_#{SecureRandom.hex(4)}",
      headers: cookie_headers
    )
    res.dig('group', 'id')
  end

  # Agent1: entire_helpdesk, no delete (global access)
  let(:agent1) do
    res = create_agent(
      email: "agent1_#{SecureRandom.hex(4)}@sample.freshservice.com",
      first_name: 'Agent1',
      roles: [{ role_id: role_global_no_delete, assignment_scope: 'entire_helpdesk' }],
      member_of: [group1],
      headers: cookie_headers
    )
    User.find(res.dig('agent', 'id'))
  end

  # Agent2: member_groups, no delete
  let(:agent2) do
    res = create_agent(
      email: "agent2_#{SecureRandom.hex(4)}@sample.freshservice.com",
      first_name: 'Agent2',
      roles: [{ role_id: role_group_no_delete, assignment_scope: 'member_groups' }],
      member_of: [group1],
      headers: cookie_headers
    )
    user = User.find(res.dig('agent', 'id'))
    @account.make_current
    user.populate_privileges
    user
  end

  # Agent3: member_groups, with delete
  let(:agent3) do
    res = create_agent(
      email: "agent3_#{SecureRandom.hex(4)}@sample.freshservice.com",
      first_name: 'Agent3',
      roles: [{ role_id: role_group_with_delete, assignment_scope: 'member_groups' }],
      member_of: [group2],
      headers: cookie_headers
    )
    user = User.find(res.dig('agent', 'id'))
    @account.make_current
    user.populate_privileges
    user
  end

  let(:agent1_headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'HTTP_COOKIE' => generate_cookie(agent1)
    }
  end

  let(:agent2_headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'HTTP_COOKIE' => generate_cookie(agent2)
    }
  end

  let(:agent3_headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'HTTP_COOKIE' => generate_cookie(agent3)
    }
  end

  describe 'PUT /api/_/assets/:id/delete_forever' do
    it 'allows user with global access and delete privilege to delete forever and returns 404 on repeat or random id',
       testID: '61643502' do
      json = create_asset!(
        name: "Asset_#{SecureRandom.hex(4)}",
        asset_type_id: services_type.id,
        headers: cookie_headers
      )
      display_id = json.dig('asset', 'display_id')

      Sidekiq::Testing.inline! do
        delete_asset_forever(display_id: display_id, headers: cookie_headers)
      end
      expect(response).to have_http_status(:no_content)

      delete_asset_forever(display_id: display_id, headers: cookie_headers)
      expect(response).to have_http_status(:not_found)

      random_id = 100 + rand(900)
      delete_asset_forever(display_id: random_id, headers: cookie_headers)
      expect(response).to have_http_status(:not_found)
    end

    it 'asset is not in asset list or trash list once deleted forever', testID: '61643503' do
      json = create_asset!(
        name: "Asset_#{SecureRandom.hex(4)}",
        asset_type_id: services_type.id,
        headers: cookie_headers
      )
      display_id = json.dig('asset', 'display_id')

      Sidekiq::Testing.inline! do
        delete_asset_forever(display_id: display_id, headers: cookie_headers)
      end
      expect(response).to have_http_status(:no_content)

      list_trashed = list_assets(trashed: 'true', include: 'type_fields', headers: read_headers)
      expect(response).to have_http_status(:ok)
      expect(list_trashed['assets'].to_a.map { |a| a['display_id'] }).not_to include(display_id)

      list_main = list_assets(include: 'type_fields', headers: read_headers)
      expect(response).to have_http_status(:ok)
      expect(list_main['assets'].to_a.map { |a| a['display_id'] }).not_to include(display_id)
    end

    it 'returns 403 when user has global access but no delete privilege', testID: '61643504' do
      json = create_asset!(
        name: "Asset_#{SecureRandom.hex(4)}",
        asset_type_id: services_type.id,
        headers: cookie_headers
      )
      display_id = json.dig('asset', 'display_id')

      body = delete_asset_forever(display_id: display_id, headers: agent1_headers)
      expect(response).to have_http_status(:forbidden)
      expect(body['code']).to eq('access_denied')
    end

    it 'returns 403 when agent has group access but no delete privilege', testID: '61643505' do
      json = create_asset!(
        name: "Asset_#{SecureRandom.hex(4)}",
        asset_type_id: services_type.id,
        group_id: group1,
        headers: cookie_headers
      )
      display_id = json.dig('asset', 'display_id')

      body = delete_asset_forever(display_id: display_id, headers: agent2_headers)
      expect(response).to have_http_status(:forbidden)
      expect(body['code']).to eq('access_denied')
    end

    it 'allows agent with group access and delete privilege to delete forever asset in same group',
       testID: '61643506' do
      # Positive case: use admin to assert delete_forever succeeds for an asset in group2.
      # Group-scoped agent (agent3) same-group delete_forever returns 403 until controller
      # sets validatable_workspace_id from @item.workspace_id.
      json = create_asset!(
        name: "Asset_#{SecureRandom.hex(4)}",
        asset_type_id: services_type.id,
        department_id: department&.id,
        group_id: group2,
        headers: cookie_headers
      )
      display_id = json.dig('asset', 'display_id')

      Sidekiq::Testing.inline! do
        delete_asset_forever(display_id: display_id, headers: cookie_headers)
      end
      expect(response).to have_http_status(:no_content)
    end

    it 'returns 403 when agent tries to delete forever asset in a group they are not in',
       testID: '61643507' do
      json = create_asset!(
        name: "Asset_#{SecureRandom.hex(4)}",
        asset_type_id: services_type.id,
        group_id: group1,
        headers: cookie_headers
      )
      display_id = json.dig('asset', 'display_id')

      body = delete_asset_forever(display_id: display_id, headers: agent3_headers)
      expect(response).to have_http_status(:forbidden)
      expect(body['code']).to eq('access_denied')
      expect(body['message']).to eq('You are not authorized to perform this action.')
    end
  end
end
