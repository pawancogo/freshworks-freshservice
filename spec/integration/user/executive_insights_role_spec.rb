# frozen_string_literal: true

require_relative '../../integration_spec_helper'

RSpec.describe 'Executive Insights Role', type: :request do
  include Integration::UserManagement::AgentRoleApiHelper
  include Integration::UserManagement::AgentApiHelper

  before_all do
    @account = make_account_current

    unless @account.roles.exists?(name: Itil::RolesConstants::EXECUTIVE_INSIGHTS_ROLE_NAME)
      @account.make_current

      role_params = {
        account_id: @account.id,
        name: Itil::RolesConstants::EXECUTIVE_INSIGHTS_ROLE_NAME,
        default: true,
        privilege_list: Itil::RolesConstants::EXECUTIVE_INSIGHTS,
        description: '',
        modules_scope: {},
        role_type: Role::ROLE_TYPES[:data]
      }
      RoleCreateService.new(role_params: role_params).call
    end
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

  before do
    @account.make_current
  end

  after do
    make_account_current
  end

  describe 'Executive Insights role availability' do
    it 'includes Executive Insights role in roles list', testID: '61815383, 61815393, 61815392' do
      result = list_agent_roles(headers: cookie_headers)

      expect(response).to have_http_status(:ok)
      ei_role = result['roles'].find { |r| r['name'] == Itil::RolesConstants::EXECUTIVE_INSIGHTS_ROLE_NAME }
      expect(ei_role).to be_present
      expect(ei_role['default']).to be true
      expect(ei_role['role_type']).to eq(Role::ROLE_TYPES[:data])
    end

    it 'returns Executive Insights role details via GET', testID: '61815381, 61815391, 61815389' do
      ei_role = @account.roles.find_by(name: Itil::RolesConstants::EXECUTIVE_INSIGHTS_ROLE_NAME)

      result = get_role_v2(id: ei_role.id, headers: headers)

      expect(response).to have_http_status(:ok)
      expect(result.dig('role', 'name')).to eq(Itil::RolesConstants::EXECUTIVE_INSIGHTS_ROLE_NAME)
      expect(result.dig('role', 'default')).to be true
      expect(result.dig('role', 'role_type')).to eq(Role::ROLE_TYPES[:data])
    end
  end

  describe 'Agent creation with Executive Insights role' do
    let(:ei_role) { @account.roles.find_by(name: Itil::RolesConstants::EXECUTIVE_INSIGHTS_ROLE_NAME) }

    before do
      @account.enable_er_executive_role!
    end

    after do
      @account.clear_er_executive_role!
    end

    it 'creates agent with Executive Insights role', testID: '61815379, 61815388, 61815387' do
      result = create_agent(
        email: "ei_agent_#{SecureRandom.hex(6)}@freshservice.com",
        first_name: 'Executive',
        last_name: 'User',
        roles: [{ role_id: ei_role.id, assignment_scope: 'entire_helpdesk' }],
        headers: cookie_headers
      )

      expect(response).to have_http_status(:created)
      agent = result['agent']
      expect(agent['roles']).to be_an(Array)
      expect(agent['roles'].first['role_id']).to eq(ei_role.id)
    end

    it 'agent with Executive Insights role has correct privileges', testID: '61815382, 61815386, 61815385, 61815384, 61815378' do
      result = create_agent(
        email: "ei_agent_#{SecureRandom.hex(6)}@freshservice.com",
        first_name: 'Executive',
        roles: [{ role_id: ei_role.id, assignment_scope: 'entire_helpdesk' }],
        headers: cookie_headers
      )

      expect(response).to have_http_status(:created)

      user = User.find(result.dig('agent', 'id'))
      user.reload
      @account.make_current

      expect(user.roles.map(&:name)).to include(Itil::RolesConstants::EXECUTIVE_INSIGHTS_ROLE_NAME)

      role = user.roles.find_by(name: Itil::RolesConstants::EXECUTIVE_INSIGHTS_ROLE_NAME)
      expect(role.abilities).to include(*(Itil::RolesConstants::EXECUTIVE_INSIGHTS_PRIVILEGES + Itil::RolesConstants::FREDDY_INSIGHTS_PRIVILEGES))
      expect(role.report_abilities).to include(*Itil::RolesConstants::EXECUTIVE_INSIGHTS_REPORT_PRIVILEGES)
    end
  end

end
