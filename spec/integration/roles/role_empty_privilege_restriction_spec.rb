# frozen_string_literal: true
require_relative '../../integration_spec_helper'

RSpec.describe 'Roles API — privilege validation', type: :request do
  include Integration::UserManagement::AgentRoleApiHelper

  before_all do
    @account = make_account_current
  end

  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:cookie_headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT'       => 'application/json',
      'HTTP_COOKIE'  => generate_cookie(admin_user)
    }
  end

  before do
    @account.make_current
    @account.enable_er_restrict_empty_role!
  end

  after do
    @account.clear_er_restrict_empty_role!
    Account.reset_current_account
  end

  # ── CREATE ─────────────────────────────────────────────────────────────────

  describe 'creating a role' do
    it 'fails when the privilege_list key is absent', testID: 'TC-61824425' do
      post Integration::UserManagement::AgentRoleApiHelper::AGENT_ROLES_PATH,
           params: { api_role: { name: "role_#{SecureRandom.hex(6)}", role_type: Role::ROLE_TYPES[:admin] } }.to_json,
           headers: cookie_headers

      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      error = json['errors'].first
      expect(error['field']).to eq('privilege_list')
      expect(error['code']).to eq('missing_field')
    end

    it 'fails when privilege_list is an empty array', testID: 'TC-61824672' do
      result = create_role(
        name: "role_#{SecureRandom.hex(6)}",
        role_type: Role::ROLE_TYPES[:data],
        privileges: [],
        headers: cookie_headers
      )

      expect(response).to have_http_status(:bad_request)
      error = result['errors'].first
      expect(error['field']).to eq('privilege_list')
      expect(error['message']).to eq(I18n.t('validation.role_privileges_cannot_be_empty'))
    end

    it 'fails when privilege_list contains only blank strings', testID: 'TC-61824673' do
      result = create_role(
        name: "role_#{SecureRandom.hex(6)}",
        role_type: Role::ROLE_TYPES[:data],
        privileges: ['', ' '],
        headers: cookie_headers
      )

      expect(response).to have_http_status(:bad_request)
      error = result['errors'].first
      expect(error['field']).to eq('privilege_list')
      expect(error['message']).to eq(I18n.t('validation.role_privileges_cannot_be_empty'))
    end

    it 'fails when every invalid privilege names are provided', testID: 'TC-61824674' do
      result = create_role(
        name: "role_#{SecureRandom.hex(6)}",
        role_type: Role::ROLE_TYPES[:admin],
        privileges: %w[junk_priv totally_invalid],
        headers: cookie_headers
      )

      expect(response).to have_http_status(:bad_request)
      error = result['errors'].first
      expect(error['field']).to eq('privilege_list')
      expect(error['message']).to eq(I18n.t('validation.role_privileges_all_invalid'))
    end

    it 'succeeds when valid privilege names are provided', testID: 'TC-61823385' do
      result = create_role(
        name: "role_#{SecureRandom.hex(6)}",
        role_type: Role::ROLE_TYPES[:admin],
        privileges: %w[view_admin manage_agents],
        headers: cookie_headers
      )

      expect(response).to have_http_status(:created)
      expect(result.dig('role', 'id')).to be_present
    end
  end

  # ── UPDATE ─────────────────────────────────────────────────────────────────

  describe 'updating a role' do
    let(:existing_role) do
      result = create_role(
        name: "role_#{SecureRandom.hex(6)}",
        role_type: Role::ROLE_TYPES[:admin],
        privileges: %w[view_admin manage_agents],
        headers: cookie_headers
      )
      Role.find(result.dig('role', 'id'))
    end

    it 'fails when privilege_list is set to an empty array', testID: 'TC-61824677' do
      result = update_role(id: existing_role.id, privileges: [], headers: cookie_headers)

      expect(response).to have_http_status(:bad_request)
      error = result['errors'].first
      expect(error['field']).to eq('privilege_list')
      expect(error['message']).to eq(I18n.t('validation.role_privileges_cannot_be_empty'))
    end

    it 'fails when invalid privilege names are provided', testID: 'TC-61824678' do
      result = update_role(id: existing_role.id, privileges: %w[junk_priv totally_invalid], headers: cookie_headers)

      expect(response).to have_http_status(:bad_request)
      error = result['errors'].first
      expect(error['field']).to eq('privilege_list')
      expect(error['message']).to eq(I18n.t('validation.role_privileges_all_invalid'))
    end

    it 'fails on a name-only update when the stored role has no privileges', testID: 'TC-61824679' do
      existing_role.update_column(:privileges, 0)

      result = update_role(id: existing_role.id, name: "renamed_#{SecureRandom.hex(4)}", headers: cookie_headers)

      expect(response).to have_http_status(:bad_request)
      error = result['errors'].first
      expect(error['field']).to eq('privilege_list')
      expect(error['message']).to eq(I18n.t('validation.role_privileges_cannot_be_empty'))
    end

    it 'succeeds when valid privilege names are provided', testID: 'TC-61824681' do
      result = update_role(id: existing_role.id, privileges: %w[view_admin view_roles], headers: cookie_headers)

      expect(response).to have_http_status(:ok)
      expect(result.dig('role', 'id')).to eq(existing_role.id)
    end

    it 'succeeds on a name-only update when the role has valid privileges', testID: 'TC-61824680' do
      new_name = "renamed_#{SecureRandom.hex(4)}"
      result = update_role(id: existing_role.id, name: new_name, headers: cookie_headers)

      expect(response).to have_http_status(:ok)
      expect(result.dig('role', 'name')).to eq(new_name)
    end
  end
end
