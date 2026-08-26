# frozen_string_literal: true

RSpec.describe 'API Roles', type: :request do
  include Integration::UserManagement::AgentRoleApiHelper

  before_all do
    @account = make_account_current
  end

  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(admin_user)
    }
  end
  let(:cookie_headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'HTTP_COOKIE' => generate_cookie(admin_user)
    }
  end
  let(:default_role) { @account.roles.find_by(name: 'Account Admin') }
  let(:custom_role) do
    result = create_role(
      name: "test_role_#{SecureRandom.hex(6)}",
      role_type: 1,
      privileges: %w[view_admin manage_workspace view_agents manage_agents delete_agent view_roles manage_roles],
      headers: cookie_headers
    )
    Role.find(result.dig('role', 'id'))
  end

  before do
    @account.make_current
    enable_feature(:custom_roles)
  end

  after do
    make_account_current
    disable_feature(:custom_roles)
  end

  # -- SHOW --
  describe 'GET /api/v2/roles/:id' do
    it 'returns all details for a default role', testID: '61648942' do
      result = get_role_v2(id: default_role.id, headers: headers)

      expect(response).to have_http_status(:ok)
      role_data = result['role']
      expect(role_data['id']).to eq(default_role.id)
      expect(role_data['name']).to eq(default_role.name)
      expect(role_data['description']).to eq(default_role.description)
      expect(role_data['default']).to be(true)
      expect(role_data['role_type']).to eq(default_role.role_type)
    end

    it 'returns name and description for a custom role', testID: '61648943' do
      result = get_role_v2(id: custom_role.id, headers: headers)

      expect(response).to have_http_status(:ok)
      expect(result.dig('role', 'name')).to eq(custom_role.name)
      expect(result.dig('role', 'description')).to eq(custom_role.description)
    end

    it 'returns 404 for non-existent role_id', testID: '61648944' do
      get_role_v2(id: 999_999_999, headers: headers)

      expect(response).to have_http_status(:not_found)
    end

    it 'returns correct description for custom and default roles', testID: '61648945' do
      custom_result = get_role_v2(id: custom_role.id, headers: headers)
      expect(custom_result.dig('role', 'description')).to eq(custom_role.description)

      default_result = get_role_v2(id: default_role.id, headers: headers)
      expect(default_result.dig('role', 'description')).to eq(default_role.description)
    end

    it 'returns correct name for custom and default roles', testID: '61648946' do
      custom_result = get_role_v2(id: custom_role.id, headers: headers)
      expect(custom_result.dig('role', 'name')).to eq(custom_role.name)

      default_result = get_role_v2(id: default_role.id, headers: headers)
      expect(default_result.dig('role', 'name')).to eq(default_role.name)
    end

    it 'returns correct default attribute for custom and default roles', testID: '61648949' do
      custom_result = get_role_v2(id: custom_role.id, headers: headers)
      expect(custom_result.dig('role', 'default')).to be(false)

      default_result = get_role_v2(id: default_role.id, headers: headers)
      expect(default_result.dig('role', 'default')).to be(true)
    end
  end

  # -- CREATE + SHOW (timestamp and attribute tests) --
  describe 'POST /api/_/roles + GET /api/v2/roles/:id' do
    it 'returns created_at timestamp with current date', testID: '61648950' do
      create_result = create_role(
        name: "timestamp_role_#{SecureRandom.hex(6)}",
        role_type: 1,
        privileges: %w[view_admin manage_workspace view_roles],
        headers: cookie_headers
      )
      expect(response).to have_http_status(:created)
      role_id = create_result.dig('role', 'id')

      result = get_role_v2(id: role_id, headers: headers)
      expect(response).to have_http_status(:ok)
      expect(result.dig('role', 'created_at')).to include(Date.current.to_s)
    end

    it 'returns updated_at timestamp with current date', testID: '61648951' do
      create_result = create_role(
        name: "timestamp_role_#{SecureRandom.hex(6)}",
        role_type: 1,
        privileges: %w[view_admin manage_workspace view_roles],
        headers: cookie_headers
      )
      expect(response).to have_http_status(:created)
      role_id = create_result.dig('role', 'id')

      result = get_role_v2(id: role_id, headers: headers)
      expect(response).to have_http_status(:ok)
      expect(result.dig('role', 'updated_at')).to include(Date.current.to_s)
    end

    it 'returns nil description when role is created without description', testID: '61648953' do
      create_result = create_role(
        name: "no_desc_role_#{SecureRandom.hex(6)}",
        role_type: 1,
        privileges: %w[view_admin manage_workspace],
        headers: cookie_headers
      )
      expect(response).to have_http_status(:created)
      role_id = create_result.dig('role', 'id')

      result = get_role_v2(id: role_id, headers: headers)
      expect(response).to have_http_status(:ok)
      expect(result.dig('role', 'description')).to be_nil
    end
  end

  # -- UPDATE + SHOW --
  describe 'PUT /api/_/roles/:id' do
    it 'reflects updated description in API response', testID: '61648952' do
      updated_description = 'testsk'

      update_role(id: custom_role.id, description: updated_description, headers: cookie_headers)
      expect(response).to have_http_status(:ok)

      result = get_role_v2(id: custom_role.id, headers: headers)
      expect(response).to have_http_status(:ok)
      expect(result.dig('role', 'description')).to eq(updated_description)
    end
  end
end
