# frozen_string_literal: true

require_relative '../../integration_spec_helper'

RSpec.describe 'API Roles (private index & show)', type: :request do
  include Integration::UserManagement::AgentRoleApiHelper

  let(:cookie_headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'HTTP_COOKIE' => generate_cookie(@agent)
    }
  end

  let(:account_admin_role) { @account.roles.find_by!(name: Itil::RolesConstants::ACCOUNT_ADMIN) }

  before do
    @account.make_current
  end

  shared_examples 'account admin entity privileges in API' do |expect_listed:|
    entity_privs = %w[view_entities manage_entities]

    it 'matches expectations on GET /api/_/roles (index)' do
      list_agent_roles(headers: cookie_headers)
      expect(response).to have_http_status(:ok)
      admin_payload = parsed_response['roles'].find { |r| r['id'] == account_admin_role.id }
      expect(admin_payload).to be_present
      privs = Array(admin_payload['privileges']).map(&:to_s)
      if expect_listed
        expect(privs).to include(*entity_privs)
      else
        expect(privs & entity_privs).to be_empty
      end
    end

    it 'matches expectations on GET /api/_/roles/:id (show)' do
      get_agent_role(id: account_admin_role.id, headers: cookie_headers)
      expect(response).to have_http_status(:ok)
      privs = Array(parsed_response.dig('role', 'privileges')).map(&:to_s)
      if expect_listed
        expect(privs).to include(*entity_privs)
      else
        expect(privs & entity_privs).to be_empty
      end
    end
  end

  shared_examples 'account admin entity privileges in public API' do |expect_listed:|
    entity_privs = %w[view_entities manage_entities]

    it 'matches expectations on GET /api/v2/roles (index)' do
      list_agent_roles_v2(headers: cookie_headers)
      expect(response).to have_http_status(:ok)
      admin_payload = parsed_response['roles'].find { |r| r['id'] == account_admin_role.id }
      expect(admin_payload).to be_present
      privs = Array(admin_payload['privileges']).map(&:to_s)
      if expect_listed
        expect(privs).to include(*entity_privs)
      else
        expect(privs & entity_privs).to be_empty
      end
    end

    it 'matches expectations on GET /api/v2/roles/:id (show)' do
      get_role_v2(id: account_admin_role.id, headers: cookie_headers)
      expect(response).to have_http_status(:ok)
      privs = Array(parsed_response.dig('role', 'privileges')).map(&:to_s)
      if expect_listed
        expect(privs).to include(*entity_privs)
      else
        expect(privs & entity_privs).to be_empty
      end
    end
  end

  describe 'multi_entity_ui flag and Account Admin privileges in JSON' do
    context 'when multi_entity_ui is disabled' do
      before { @account.clear_multi_entity_ui! }

      include_examples 'account admin entity privileges in API', expect_listed: false
    end

    context 'when multi_entity_ui is enabled' do
      before { @account.enable_multi_entity_ui! }

      include_examples 'account admin entity privileges in API', expect_listed: true
    end
  end

  describe 'multi_entity_ui flag and Account Admin privileges in public API JSON' do
    context 'when multi_entity_ui is disabled' do
      before { @account.clear_multi_entity_ui! }

      include_examples 'account admin entity privileges in public API', expect_listed: false
    end

    context 'when multi_entity_ui is enabled' do
      before { @account.enable_multi_entity_ui! }

      include_examples 'account admin entity privileges in public API', expect_listed: true
    end
  end
end
