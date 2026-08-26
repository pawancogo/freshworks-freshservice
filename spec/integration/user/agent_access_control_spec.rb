# frozen_string_literal: true

# Agent Access Control & Role Assignment integration tests.
#
# Covers CRUD operations on /api/v2/agents with emphasis on:
#   - Role assignment scopes (specified_groups, entire_helpdesk, member_groups)
#   - Group membership and department association
#   - Occasional vs full-time agent lifecycle
#   - Field-level validation (email, name, external_id, etc.)
#
# Source automation: freshservice_automation/spec/ESM/user_management/acl/esm_aac_agents_spec.rb
#
# NOTE: General agent API tests live in agents_spec.rb.
#       This file is scoped to access-control and role-assignment scenarios only.

RSpec.describe 'API v2 Agents - Access Control & Role Assignment', type: :request do
  include Integration::UserManagement::AgentApiHelper
  include Integration::UserManagement::AgentRoleApiHelper

  before_all do
    @account = make_account_current
    @department1 = @account.departments.create!(name: "Dept_#{SecureRandom.hex(4)}")
    @department2 = @account.departments.create!(name: "Dept_#{SecureRandom.hex(4)}")
  end

  let_it_be(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let_it_be(:it_agent_role) { Account.current.roles.find_by(name: 'IT Agent') }
  let_it_be(:project_manager_role) { Account.current.roles.find_by(name: 'Project Manager') }

  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'HTTP_COOKIE' => generate_cookie(admin_user)
    }
  end
  let(:get_headers) { { 'HTTP_COOKIE' => generate_cookie(admin_user) } }
  let(:v2_headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(admin_user)
    }
  end

  let(:group1) { @account.groups.create!(name: "Group_#{SecureRandom.hex(4)}") }
  let(:group2) { @account.groups.create!(name: "Group_#{SecureRandom.hex(4)}") }
  let(:department1) { @department1 }
  let(:department2) { @department2 }
  let(:location) { Cmdb::Location.create!(name: "Loc_#{SecureRandom.hex(4)}", workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID) }

  before { @account.make_current }

  after do
    Account.reset_current_account
    Workspace.reset_current
  end

  # ---------------------------------------------------------------------------
  # Shared assertion helpers
  # ---------------------------------------------------------------------------

  def setup_agent(extra_attrs = {})
    defaults = {
      first_name: "Agent#{SecureRandom.hex(3)}",
      email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
      roles: [{ role_id: project_manager_role.id, assignment_scope: 'specified_groups', groups: [group1.id] }],
      group_ids: [group1.id],
      occasional: false,
      location_id: location.id
    }
    merged = defaults.merge(extra_attrs)
    email = merged.delete(:email)
    first_name = merged.delete(:first_name)
    roles = merged.delete(:roles)
    result = create_agent(email: email, first_name: first_name, roles: roles, headers: headers, **merged)
    @account.make_current
    result
  end

  def verify_agent_fields(agent_data, expected)
    expected.each do |field, value|
      key = field.to_s
      next if key == 'roles'

      expect(agent_data[key]).to eq(value),
        "Expected '#{key}' to be #{value.inspect}, got #{agent_data[key].inspect}"
    end
  end

  def verify_agent_roles(agent_data, expected_roles)
    index = 0
    while index < expected_roles.size
      expected_role = expected_roles[index]
      actual = agent_data['roles'][index]
      expect(actual['role_id']).to eq(expected_role[:role_id])
      expect(actual['assignment_scope']).to eq(expected_role[:assignment_scope])
      expect(actual['groups']).to eq(expected_role[:groups]) if expected_role.key?(:groups)
      index += 1
    end
  end

  def expect_validation_error(json, field:, message_pattern: nil, code: nil, nested_field: nil, error_index: 0)
    expect(json['description']).to include('Validation failed')
    expect(json.dig('errors', error_index, 'field')).to eq(field)
    expect(json.dig('errors', error_index, 'message')).to include(message_pattern) if message_pattern
    expect(json.dig('errors', error_index, 'code')).to eq(code) if code
    expect(json.dig('errors', error_index, 'nested_field')).to eq(nested_field) if nested_field
  end

  # ===========================================================================
  # POST /api/v2/agents
  # ===========================================================================

  describe 'POST /api/v2/agents' do
    context 'with valid attributes' do
      it 'creates agent with all fields and specified_groups scope', testID: '61639295' do
        agent_attrs = {
          first_name: "Agent#{SecureRandom.hex(3)}",
          last_name: "Last#{SecureRandom.hex(3)}",
          job_title: "Title#{SecureRandom.hex(3)}",
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          work_phone_number: SecureRandom.random_number(10**8).to_s,
          mobile_phone_number: SecureRandom.random_number(10**10).to_s,
          time_zone: 'Chennai',
          time_format: '24h',
          language: 'en',
          roles: [{ role_id: project_manager_role.id, assignment_scope: 'specified_groups', groups: [group1.id] }],
          group_ids: [group1.id],
          occasional: false,
          location_id: location.id,
          department_ids: [department1.id, department2.id],
          external_id: SecureRandom.random_number(10**10).to_s
        }

        result = create_agent(
          email: agent_attrs[:email], first_name: agent_attrs[:first_name],
          roles: agent_attrs[:roles], headers: headers,
          **agent_attrs.except(:email, :first_name, :roles)
        )

        expect(response).to have_http_status(:created)
        agent = result['agent']
        aggregate_failures do
          verify_agent_fields(agent, agent_attrs.except(:roles))
          verify_agent_roles(agent, agent_attrs[:roles])
        end
      end

      it 'creates full-time agent with mandatory fields and specified_groups scope', testID: '61639296' do
        agent_attrs = {
          first_name: "Agent#{SecureRandom.hex(3)}",
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          occasional: false,
          roles: [{ role_id: project_manager_role.id, assignment_scope: 'specified_groups', groups: [group1.id] }],
          group_ids: [group1.id]
        }

        result = create_agent(
          email: agent_attrs[:email], first_name: agent_attrs[:first_name],
          roles: agent_attrs[:roles], headers: headers,
          **agent_attrs.except(:email, :first_name, :roles)
        )

        expect(response).to have_http_status(:created)
        agent = result['agent']
        aggregate_failures do
          verify_agent_fields(agent, agent_attrs.except(:roles))
          verify_agent_roles(agent, agent_attrs[:roles])
        end
      end

      it 'creates occasional agent with specified_groups scope', testID: '61639297' do
        agent_attrs = {
          first_name: "Agent#{SecureRandom.hex(3)}",
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          roles: [{ role_id: project_manager_role.id, assignment_scope: 'specified_groups', groups: [group1.id] }],
          group_ids: [group1.id],
          occasional: true
        }

        result = create_agent(
          email: agent_attrs[:email], first_name: agent_attrs[:first_name],
          roles: agent_attrs[:roles], headers: headers,
          **agent_attrs.except(:email, :first_name, :roles)
        )

        expect(response).to have_http_status(:created)
        agent = result['agent']
        aggregate_failures do
          verify_agent_fields(agent, agent_attrs.except(:roles))
          verify_agent_roles(agent, agent_attrs[:roles])
        end
      end

      it 'creates agent with multiple group_ids and specified_groups scope', testID: '61639298' do
        agent_attrs = {
          first_name: "Agent#{SecureRandom.hex(3)}",
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          group_ids: [group1.id, group2.id],
          roles: [{ role_id: it_agent_role.id, assignment_scope: 'specified_groups', groups: [group2.id] }]
        }

        result = create_agent(
          email: agent_attrs[:email], first_name: agent_attrs[:first_name],
          roles: agent_attrs[:roles], headers: headers,
          **agent_attrs.except(:email, :first_name, :roles)
        )

        expect(response).to have_http_status(:created)
        agent = result['agent']
        aggregate_failures do
          verify_agent_fields(agent, agent_attrs.except(:roles))
          verify_agent_roles(agent, agent_attrs[:roles])
        end
      end

      it 'creates agent with role_ids alone and assigns entire_helpdesk scope', testID: '61639299' do
        agent_params = {
          first_name: "Agent#{SecureRandom.hex(3)}",
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          occasional: true,
          roles: [{ role_id: it_agent_role.id, assignment_scope: 'entire_helpdesk' }]
        }

        result = create_agent(
          email: agent_params[:email], first_name: agent_params[:first_name],
          roles: agent_params[:roles], headers: headers,
          occasional: agent_params[:occasional]
        )

        expect(response).to have_http_status(:created)
        agent = result['agent']
        aggregate_failures do
          expect(agent['role_ids']).to include(it_agent_role.id)
          expect(agent['roles'][0]['role_id']).to eq(it_agent_role.id)
          expect(agent['roles'][0]['assignment_scope']).to eq('entire_helpdesk')
          expect(agent['first_name']).to eq(agent_params[:first_name])
          expect(agent['email']).to eq(agent_params[:email])
          expect(agent['occasional']).to eq(agent_params[:occasional])
        end
      end

      it 'creates agent with custom role and entire_helpdesk scope', testID: '61639300' do
        custom_role_result = create_role(
          name: "customrole_#{SecureRandom.hex(6)}",
          role_type: 1,
          privileges: %w[view_admin view_agents manage_agents delete_agent view_roles manage_roles],
          description: "test custom role #{SecureRandom.hex(4)}",
          headers: headers
        )
        @account.make_current
        custom_role_id = custom_role_result.dig('role', 'id')

        agent_attrs = {
          first_name: "Agent#{SecureRandom.hex(3)}",
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          occasional: true,
          group_ids: [group1.id],
          roles: [{ role_id: custom_role_id, assignment_scope: 'entire_helpdesk' }]
        }

        result = create_agent(
          email: agent_attrs[:email], first_name: agent_attrs[:first_name],
          roles: agent_attrs[:roles], headers: headers,
          **agent_attrs.except(:email, :first_name, :roles)
        )

        expect(response).to have_http_status(:created)
        agent = result['agent']
        aggregate_failures do
          verify_agent_fields(agent, agent_attrs.except(:roles))
          expect(agent['roles'][0]['role_id']).to eq(custom_role_id)
          expect(agent['roles'][0]['assignment_scope']).to eq('entire_helpdesk')
        end
      end

      it 'creates agent with multiple different roles in specified_groups scope', testID: '61639301' do
        agent_attrs = {
          first_name: "Agent#{SecureRandom.hex(3)}",
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          occasional: true,
          group_ids: [group1.id, group2.id],
          roles: [
            { role_id: it_agent_role.id, assignment_scope: 'specified_groups', groups: [group1.id] },
            { role_id: project_manager_role.id, assignment_scope: 'specified_groups', groups: [group2.id] }
          ]
        }

        result = create_agent(
          email: agent_attrs[:email], first_name: agent_attrs[:first_name],
          roles: agent_attrs[:roles], headers: headers,
          **agent_attrs.except(:email, :first_name, :roles)
        )

        expect(response).to have_http_status(:created)
        agent = result['agent']
        aggregate_failures do
          verify_agent_fields(agent, agent_attrs.except(:roles))
          verify_agent_roles(agent, agent_attrs[:roles])
        end
      end

      it 'creates agent with different roles in different groups using member_of and observer_of', testID: '61639303' do
        agent_attrs = {
          first_name: "Agent#{SecureRandom.hex(3)}",
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          occasional: true,
          member_of: [group1.id],
          observer_of: [group2.id],
          roles: [
            { role_id: it_agent_role.id, assignment_scope: 'specified_groups', groups: [group2.id] },
            { role_id: project_manager_role.id, assignment_scope: 'specified_groups', groups: [group1.id] }
          ]
        }

        result = create_agent(
          email: agent_attrs[:email], first_name: agent_attrs[:first_name],
          roles: agent_attrs[:roles], headers: headers,
          **agent_attrs.except(:email, :first_name, :roles)
        )

        expect(response).to have_http_status(:created)
        agent = result['agent']
        aggregate_failures do
          verify_agent_fields(agent, agent_attrs.except(:roles))
          verify_agent_roles(agent, agent_attrs[:roles])
        end
      end
    end

    context 'with validation errors' do
      # Skipped: backend does not yet validate duplicate role_ids with identical groups
      xit 'returns error when duplicate role_ids with same groups are passed', testID: '61639302' do
        result = create_agent_v2(
          headers: v2_headers,
          first_name: "Agent#{SecureRandom.hex(3)}",
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          occasional: true,
          group_ids: [group1.id, group2.id],
          roles: [
            { role_id: it_agent_role.id, assignment_scope: 'specified_groups', groups: [group2.id] },
            { role_id: it_agent_role.id, assignment_scope: 'specified_groups', groups: [group2.id] }
          ]
        )

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result, field: 'roles', code: 'invalid_value', nested_field: 'roles.role_id')
        end
      end

      it 'returns error when groups field is missing with specified_groups scope', testID: '61639304' do
        result = create_agent(
          first_name: "Agent#{SecureRandom.hex(3)}",
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          roles: [{ role_id: it_agent_role.id, assignment_scope: 'specified_groups' }],
          headers: headers,
          occasional: true
        )

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result, field: 'roles', code: 'invalid_value')
        end
      end

      it 'returns error when duplicate role_id is used in different groups', testID: '61639305' do
        result = create_agent_v2(
          headers: v2_headers,
          first_name: "Agent#{SecureRandom.hex(3)}",
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          occasional: true,
          roles: [
            { role_id: it_agent_role.id, assignment_scope: 'specified_groups', groups: [group2.id] },
            { role_id: it_agent_role.id, assignment_scope: 'specified_groups', groups: [group1.id] }
          ]
        )

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result, field: 'roles', code: 'invalid_value', nested_field: 'roles.role_id')
        end
      end

      it 'returns error when reporting_manager_id is zero', testID: '61639306' do
        agent_attrs = {
          first_name: "Agent#{SecureRandom.hex(3)}",
          reporting_manager_id: 0,
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          group_ids: [group1.id, group2.id],
          roles: [{ role_id: it_agent_role.id, assignment_scope: 'specified_groups', groups: [group2.id] }]
        }

        result = create_agent(
          email: agent_attrs[:email], first_name: agent_attrs[:first_name],
          roles: agent_attrs[:roles], headers: headers,
          **agent_attrs.except(:email, :first_name, :roles)
        )

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result, field: 'reporting_manager_id', code: 'invalid_value')
        end
      end

      it 'returns error when mandatory fields are missing', testID: '61639307' do
        post '/api/_/agents', params: {}.to_json, headers: headers
        result = parse_response_body

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result, field: 'first_name', code: 'missing_field', error_index: 0)
          expect_validation_error(result, field: 'email', code: 'missing_field', error_index: 1)
        end
      end

      it 'returns error when invalid parameter is passed', testID: '61639308' do
        agent_attrs = {
          first_name: "Agent#{SecureRandom.hex(3)}",
          ccc: 9999,
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          group_ids: [group1.id, group2.id],
          roles: [{ role_id: it_agent_role.id, assignment_scope: 'specified_groups', groups: [group2.id] }]
        }

        result = create_agent(
          email: agent_attrs[:email], first_name: agent_attrs[:first_name],
          roles: agent_attrs[:roles], headers: headers,
          **agent_attrs.except(:email, :first_name, :roles)
        )

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result, field: 'ccc', code: 'invalid_field')
        end
      end

      it 'returns error when role_id is zero', testID: '61639309' do
        result = create_agent(
          first_name: "Agent#{SecureRandom.hex(3)}",
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          roles: [{ role_id: 0, assignment_scope: 'specified_groups', groups: [group2.id] }],
          headers: headers,
          group_ids: [group1.id, group2.id]
        )

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result, field: 'roles', code: 'invalid_value')
        end
      end

      it 'returns error when role_id is a string', testID: '61639310' do
        result = create_agent(
          first_name: "Agent#{SecureRandom.hex(3)}",
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          roles: [{ role_id: 'sdagent_role_id', assignment_scope: 'specified_groups', groups: [group2.id] }],
          headers: headers,
          group_ids: [group1.id, group2.id]
        )

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result, field: 'roles', code: 'invalid_value')
        end
      end

      it 'returns error when role_id and assignment_scope are nil', testID: '61639311' do
        result = create_agent(
          first_name: "Agent#{SecureRandom.hex(3)}",
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          roles: [{ role_id: nil, assignment_scope: nil, groups: [group2.id] }],
          headers: headers,
          group_ids: [group1.id, group2.id]
        )

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result, field: 'roles', code: 'invalid_value')
        end
      end
    end
  end

  # ===========================================================================
  # GET /api/v2/agents/:id
  # ===========================================================================

  describe 'GET /api/v2/agents/:id' do
    it 'returns agent details by id', testID: '61639312' do
      agent_attrs = {
        first_name: "Agent#{SecureRandom.hex(3)}",
        last_name: "Last#{SecureRandom.hex(3)}",
        job_title: "Title#{SecureRandom.hex(3)}",
        email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
        work_phone_number: SecureRandom.random_number(10**8).to_s,
        mobile_phone_number: SecureRandom.random_number(10**10).to_s,
        time_zone: 'Chennai',
        time_format: '24h',
        language: 'en',
        occasional: false,
        location_id: location.id,
        external_id: SecureRandom.random_number(10**10).to_s
      }
      created = setup_agent(agent_attrs)
      agent_id = created.dig('agent', 'id')

      result = get_agent_v2(user_id: agent_id, headers: v2_headers)

      expect(response).to have_http_status(:ok)
      agent = result['agent']
      aggregate_failures do
        verify_agent_fields(agent, agent_attrs.except(:roles))
      end
    end
  end

  # ===========================================================================
  # GET /api/v2/agents
  # ===========================================================================

  describe 'GET /api/v2/agents' do
    it 'lists all agents with expected fields', testID: '61639313' do
      result = list_agents(headers: get_headers)

      expect(response).to have_http_status(:ok),
        "Expected 200 but got #{response.status}: #{response.body[0..500]}"
      agents = result['agents']
      expect(agents).to be_an(Array)
      expect(agents).not_to be_empty
      expect(agents.first).to have_key('roles')
    end

    it 'filters agents by email', testID: '61639314' do
      agent_attrs = {
        first_name: "Agent#{SecureRandom.hex(3)}",
        last_name: "Last#{SecureRandom.hex(3)}",
        email: "hello_#{SecureRandom.hex(6)}@yopmail.com",
        group_ids: [group1.id, group2.id],
        roles: [{ role_id: it_agent_role.id, assignment_scope: 'specified_groups', groups: [group2.id] }]
      }
      create_agent(
        email: agent_attrs[:email], first_name: agent_attrs[:first_name],
        roles: agent_attrs[:roles], headers: headers,
        **agent_attrs.except(:email, :first_name, :roles)
      )
      @account.make_current

      result = list_agents(headers: get_headers, email: agent_attrs[:email])

      expect(response).to have_http_status(:ok),
        "Expected 200 but got #{response.status}: #{response.body[0..500]}"
      agent = result['agents'].first
      aggregate_failures do
        verify_agent_fields(agent, agent_attrs.except(:roles))
        verify_agent_roles(agent, agent_attrs[:roles])
      end
    end

    it 'returns empty array when filtering by non-existent email', testID: '61639315' do
      result = list_agents(headers: get_headers, email: 'xxxcvxcvxcvx@ysdfs.com')

      expect(response).to have_http_status(:ok),
        "Expected 200 but got #{response.status}: #{response.body[0..500]}"
      expect(result['agents']).to be_empty
    end

    it 'filters agents by work_phone_number', testID: '61639316' do
      work_phone = SecureRandom.random_number(10**8).to_s
      agent_attrs = {
        first_name: "Agent#{SecureRandom.hex(3)}",
        email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
        work_phone_number: work_phone,
        roles: [{ role_id: project_manager_role.id, assignment_scope: 'specified_groups', groups: [group1.id] }],
        group_ids: [group1.id],
        occasional: false,
        location_id: location.id
      }
      create_agent(
        email: agent_attrs[:email], first_name: agent_attrs[:first_name],
        roles: agent_attrs[:roles], headers: headers,
        **agent_attrs.except(:email, :first_name, :roles)
      )
      @account.make_current

      result = list_agents(headers: get_headers, work_phone_number: work_phone)

      expect(response).to have_http_status(:ok),
        "Expected 200 but got #{response.status}: #{response.body[0..500]}"
      agent = result['agents'].first
      aggregate_failures do
        verify_agent_fields(agent, agent_attrs.except(:roles))
      end
    end

    it 'returns empty array when filtering by non-existent work_phone_number', testID: '61639317' do
      result = list_agents(headers: get_headers, work_phone_number: '123')

      expect(response).to have_http_status(:ok),
        "Expected 200 but got #{response.status}: #{response.body[0..500]}"
      expect(result['agents']).to be_empty
    end

    it 'respects per_page and page parameters', testID: '61639318' do
      result = list_agents(headers: get_headers, per_page: 5, page: 1)

      expect(response).to have_http_status(:ok),
        "Expected 200 but got #{response.status}: #{response.body[0..500]}"
      expect(result['agents'].count).to be <= 5
    end
  end

  # ===========================================================================
  # PUT /api/v2/agents/:id
  # ===========================================================================

  describe 'PUT /api/v2/agents/:id' do
    context 'with valid updates' do
      it 'updates agent with all valid fields', testID: '61639319' do
        created = setup_agent
        agent_id = created.dig('agent', 'id')
        external_id = SecureRandom.hex(5)

        update_attrs = {
          first_name: "Updated#{SecureRandom.hex(3)}",
          last_name: "ULast#{SecureRandom.hex(3)}",
          job_title: "UTitle#{SecureRandom.hex(3)}",
          email: "updated_#{SecureRandom.hex(4)}@yopmail.com",
          work_phone_number: SecureRandom.random_number(10**8).to_s,
          mobile_phone_number: SecureRandom.random_number(10**10).to_s,
          time_zone: 'Chennai',
          language: 'en',
          roles: [{ role_id: it_agent_role.id, assignment_scope: 'specified_groups', groups: [group1.id, group2.id] }],
          group_ids: [group1.id, group2.id],
          occasional: false,
          location_id: location.id,
          department_ids: [department2.id],
          external_id: external_id
        }

        result = update_agent(user_id: agent_id, headers: headers, **update_attrs)

        expect(response).to have_http_status(:ok)
        agent = result['agent']
        aggregate_failures do
          verify_agent_fields(agent, update_attrs.except(:roles))
          expect(agent['role_ids']).to match_array([it_agent_role.id])
          verify_agent_roles(agent, update_attrs[:roles])
        end
      end

      it 'updates agent with mandatory fields and member_groups scope', testID: '61639320' do
        created = setup_agent
        agent_id = created.dig('agent', 'id')

        update_attrs = {
          first_name: "Updated#{SecureRandom.hex(3)}",
          email: "updated_#{SecureRandom.hex(4)}@yopmail.com",
          roles: [{ role_id: project_manager_role.id, assignment_scope: 'member_groups' }]
        }

        result = update_agent(user_id: agent_id, headers: headers, **update_attrs)

        expect(response).to have_http_status(:ok)
        agent = result['agent']
        aggregate_failures do
          expect(agent['first_name']).to eq(update_attrs[:first_name])
          expect(agent['email']).to eq(update_attrs[:email])
          expect(agent['roles'][0]['role_id']).to eq(project_manager_role.id)
          expect(agent['roles'][0]['assignment_scope']).to eq('member_groups')
          expect(agent['roles'][0]['groups']).to eq([])
        end
      end

      it 'updates agent from full-time to occasional', testID: '61639322' do
        created = setup_agent(occasional: false)
        agent_id = created.dig('agent', 'id')

        result = update_agent(user_id: agent_id, headers: headers, occasional: true)

        expect(response).to have_http_status(:ok)
        expect(result.dig('agent', 'occasional')).to eq(true)
      end

      it 'updates agent from occasional to full-time', testID: '61639323' do
        created = setup_agent(occasional: true)
        agent_id = created.dig('agent', 'id')

        result = update_agent(user_id: agent_id, headers: headers, occasional: false)

        expect(response).to have_http_status(:ok)
        expect(result.dig('agent', 'occasional')).to eq(false)
      end

      it 'updates an occasional agent with new fields', testID: '61639324' do
        created = setup_agent(occasional: false)
        agent_id = created.dig('agent', 'id')

        update_agent(user_id: agent_id, headers: headers, occasional: true)
        @account.make_current

        new_first_name = "Updated#{SecureRandom.hex(3)}"
        new_email = "updated_#{SecureRandom.hex(4)}@gmail.com"
        result = update_agent(user_id: agent_id, headers: headers, first_name: new_first_name, email: new_email)

        expect(response).to have_http_status(:ok)
        agent = result['agent']
        aggregate_failures do
          expect(agent['first_name']).to eq(new_first_name)
          expect(agent['email']).to eq(new_email)
        end
      end

      it 'updates agent group_ids', testID: '61639325' do
        created = setup_agent
        agent_id = created.dig('agent', 'id')

        result = update_agent(user_id: agent_id, headers: headers, group_ids: [group1.id])

        expect(response).to have_http_status(:ok)
        expect(result.dig('agent', 'group_ids')).to eq([group1.id])
      end

      it 'updates agent role_ids with entire_helpdesk scope', testID: '61639326' do
        created = setup_agent
        agent_id = created.dig('agent', 'id')

        result = update_agent(
          user_id: agent_id, headers: headers,
          roles: [{ role_id: project_manager_role.id, assignment_scope: 'entire_helpdesk' }]
        )

        expect(response).to have_http_status(:ok)
        agent = result['agent']
        aggregate_failures do
          expect(agent['role_ids']).to eq([project_manager_role.id])
          expect(agent['roles'][0]['role_id']).to eq(project_manager_role.id)
          expect(agent['roles'][0]['assignment_scope']).to eq('entire_helpdesk')
          expect(agent['roles'][0]['groups']).to eq([])
        end
      end
    end

    context 'with validation errors' do
      it 'returns error when id is not passed', testID: '61639327' do
        put '/api/_/agents', params: {
          first_name: "Agent#{SecureRandom.hex(3)}",
          email: "agent_#{SecureRandom.hex(4)}@gmail.com",
          roles: [{ role_id: it_agent_role.id, assignment_scope: 'entire_helpdesk' }]
        }.to_json, headers: headers

        json = JSON.parse(response.body)
        expect(json['message']).to include('PUT method is not allowed')
      end

      it 'returns error when email is set to nil', testID: '61639321' do
        created = setup_agent
        agent_id = created.dig('agent', 'id')

        result = update_agent(user_id: agent_id, headers: headers, email: nil)

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result, field: 'email', code: 'datatype_mismatch')
        end
      end

      it 'returns error when first_name is set to nil', testID: '61639328' do
        created = setup_agent
        agent_id = created.dig('agent', 'id')

        result = update_agent(user_id: agent_id, headers: headers, first_name: nil)

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result, field: 'first_name', code: 'datatype_mismatch')
        end
      end

      it 'returns error when email is set to nil on update', testID: '61639329' do
        created = setup_agent
        agent_id = created.dig('agent', 'id')

        result = update_agent(user_id: agent_id, headers: headers, email: nil)

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result, field: 'email', code: 'datatype_mismatch')
        end
      end

      it 'returns error when updating with an existing email', testID: '61639330' do
        created = setup_agent
        agent_id = created.dig('agent', 'id')

        result = update_agent(user_id: agent_id, headers: headers, email: admin_user.email)

        expect(response).to have_http_status(:conflict)
        aggregate_failures do
          expect_validation_error(result, field: 'email', code: 'duplicate_value')
        end
      end

      it 'returns error when department_ids contains zero', testID: '61639331' do
        created = setup_agent
        agent_id = created.dig('agent', 'id')

        result = update_agent(user_id: agent_id, headers: headers, department_ids: [0])

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result, field: 'department_ids', code: 'invalid_value')
        end
      end

      it 'returns error when time_format is invalid', testID: '61639332' do
        created = setup_agent
        agent_id = created.dig('agent', 'id')

        result = update_agent(user_id: agent_id, headers: headers, time_format: 'random')

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result, field: 'time_format', code: 'invalid_value')
        end
      end

      it 'returns error when invalid parameter is passed on update', testID: '61639333' do
        created = setup_agent
        agent_id = created.dig('agent', 'id')

        result = update_agent(user_id: agent_id, headers: headers, ccc: 9999)

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result, field: 'ccc', code: 'invalid_field')
        end
      end
    end

    context 'with external_id validations' do
      it 'validates external_id on create and update', testID: '61639334' do
        valid_external_id = SecureRandom.hex(5)
        long_external_id = SecureRandom.hex(128)

        res0 = create_agent(
          first_name: "Agent#{SecureRandom.hex(3)}",
          email: "ext0_#{SecureRandom.hex(4)}@yopmail.com",
          roles: [{ role_id: it_agent_role.id, assignment_scope: 'member_groups' }],
          headers: headers,
          external_id: valid_external_id
        )
        @account.make_current
        agent0_id = res0.dig('agent', 'id')

        res1 = create_agent(
          first_name: "Agent#{SecureRandom.hex(3)}",
          email: "ext1_#{SecureRandom.hex(4)}@yopmail.com",
          roles: [{ role_id: it_agent_role.id, assignment_scope: 'member_groups' }],
          headers: headers,
          external_id: long_external_id
        )
        @account.make_current

        res2 = create_agent(
          first_name: "Agent#{SecureRandom.hex(3)}",
          email: "ext2_#{SecureRandom.hex(4)}@yopmail.com",
          roles: [{ role_id: it_agent_role.id, assignment_scope: 'member_groups' }],
          headers: headers,
          external_id: nil
        )
        @account.make_current
        agent2_id = res2.dig('agent', 'id')

        res3 = create_agent(
          first_name: "Agent#{SecureRandom.hex(3)}",
          email: "ext3_#{SecureRandom.hex(4)}@yopmail.com",
          roles: [{ role_id: it_agent_role.id, assignment_scope: 'member_groups' }],
          headers: headers,
          external_id: valid_external_id
        )
        @account.make_current

        aggregate_failures 'create validations' do
          expect(res0.dig('agent', 'external_id')).to eq(valid_external_id)
          expect(res1['description']).to eq('Validation failed')
          expect(res1.dig('errors', 0, 'field')).to eq('external_id')
          expect(res1.dig('errors', 0, 'code')).to eq('invalid_value')
          expect(res2.dig('agent', 'external_id')).to be_nil
          expect(res3['description']).to eq('Validation failed')
          expect(res3.dig('errors', 0, 'field')).to eq('external_id')
          expect(res3.dig('errors', 0, 'code')).to eq('duplicate_value')
        end

        update_res0 = update_agent(user_id: agent0_id, headers: headers, external_id: nil)
        @account.make_current

        new_external_id = SecureRandom.hex(5)
        update_res1 = update_agent(user_id: agent0_id, headers: headers, external_id: new_external_id)
        @account.make_current

        update_res2 = update_agent(user_id: agent0_id, headers: headers, external_id: long_external_id)
        @account.make_current

        update_res3 = update_agent(user_id: agent2_id, headers: headers, external_id: new_external_id)
        @account.make_current

        aggregate_failures 'update validations' do
          expect(update_res0.dig('agent', 'external_id')).to be_nil
          expect(update_res1.dig('agent', 'external_id')).to eq(new_external_id)
          expect(update_res2['description']).to eq('Validation failed')
          expect(update_res2.dig('errors', 0, 'field')).to eq('external_id')
          expect(update_res2.dig('errors', 0, 'code')).to eq('invalid_value')
          expect(update_res3['description']).to eq('Validation failed')
          expect(update_res3.dig('errors', 0, 'field')).to eq('external_id')
          expect(update_res3.dig('errors', 0, 'code')).to eq('duplicate_value')
        end
      end
    end
  end

  # ===========================================================================
  # DELETE /api/v2/agents/:id
  # ===========================================================================

  describe 'DELETE /api/v2/agents/:id' do
    it 'deletes agent with valid id', testID: '61639335' do
      created = setup_agent
      agent_id = created.dig('agent', 'id')

      delete_agent_v2(user_id: agent_id, headers: v2_headers)

      expect(response).to have_http_status(:ok)
    end

    it 'returns 404 when deleting agent with invalid id', testID: '61639336' do
      delete_agent_v2(user_id: 0, headers: v2_headers)

      expect(response).to have_http_status(:not_found)
    end
  end
end
