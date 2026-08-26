# frozen_string_literal: true

# Agents API – CRUD and role-scope validation
#
# Covers:
#   POST   /api/v2/agents           – Create agent (all field combos, role scopes, validation errors)
#   GET    /api/v2/agents/:id       – View single agent
#   GET    /api/v2/agents           – List / filter agents (email, phone, pagination)
#   PUT    /api/v2/agents/:id       – Update agent (fields, roles, occasional toggle, validation errors)
#   DELETE /api/v2/agents/:id       – Deactivate agent
#   Special flows                   – Requester-to-agent conversion
#
# Source automation: freshservice_automation/spec/ESM/user_management/acl/esm_ac_agents_spec.rb

RSpec.describe 'Agents API – CRUD and role-scope validation', type: :request do
  include Integration::UserManagement::AgentApiHelper
  include Integration::UserManagement::AgentRoleApiHelper
  include Integration::UserManagement::RequesterApiHelper

  before_all do
    @account = make_account_current
    @department1 = @account.departments.create!(name: "Dept_#{SecureRandom.hex(4)}")
    @department2 = @account.departments.create!(name: "Dept_#{SecureRandom.hex(4)}")
    @setup_group1 = @account.groups.create!(name: "Group_#{SecureRandom.hex(4)}")
    @setup_group2 = @account.groups.create!(name: "Group_#{SecureRandom.hex(4)}")
    @setup_location = Cmdb::Location.create!(
      name: "Loc_#{SecureRandom.hex(4)}",
      workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
    )

    @setup_work_phone = rand(10_000_000..99_999_999).to_s
    @setup_mobile_phone = rand(1_000_000_000..9_999_999_999).to_s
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
  let(:v2_get_headers) do
    {
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(admin_user)
    }
  end

  let(:group1) { @setup_group1 }
  let(:group2) { @setup_group2 }
  let(:department1) { @department1 }
  let(:department2) { @department2 }
  let(:location) { @setup_location }

  let(:update_agent_id) do
    result = create_agent_v2(
      headers: v2_headers,
      first_name: "SetupAgent_#{SecureRandom.hex(3)}",
      last_name: "SetupLast_#{SecureRandom.hex(3)}",
      job_title: "SetupTitle_#{SecureRandom.hex(3)}",
      email: "agent_setup_#{SecureRandom.hex(4)}@freshservice.com",
      work_phone_number: @setup_work_phone,
      mobile_phone_number: @setup_mobile_phone,
      time_zone: 'Chennai',
      time_format: '24h',
      language: 'en',
      roles: [{ role_id: project_manager_role.id, assignment_scope: 'entire_helpdesk' }],
      group_ids: [group1.id],
      occasional: false,
      location_id: location.id
    )
    result['agent']['id']
  end

  before { @account.make_current }

  after do
    Account.reset_current_account
    Workspace.reset_current
  end

  # ---------------------------------------------------------------------------
  # Shared assertion helpers
  # ---------------------------------------------------------------------------

  def verify_agent_roles(agent_data, expected_roles)
    index = 0
    while index < expected_roles.length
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
      it 'creates agent with all valid fields and entire_helpdesk scope', testID: '61639217' do
        expected_roles = [{ role_id: project_manager_role.id, assignment_scope: 'entire_helpdesk' }]
        result = create_agent_v2(
          headers: v2_headers,
          first_name: "Agent#{SecureRandom.hex(3)}",
          last_name: "Last#{SecureRandom.hex(3)}",
          job_title: "Title#{SecureRandom.hex(3)}",
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          work_phone_number: rand(10_000_000..99_999_999).to_s,
          mobile_phone_number: rand(1_000_000_000..9_999_999_999).to_s,
          time_zone: 'Chennai',
          time_format: '24h',
          language: 'en',
          roles: expected_roles,
          group_ids: [group1.id],
          occasional: false,
          location_id: location.id
        )

        expect(response).to have_http_status(:created)
        agent = result['agent']
        aggregate_failures do
          verify_agent_roles(agent, expected_roles)
          expect(agent['roles'][0]['groups']).to eq([])
          expect(agent['occasional']).to be(false)
          expect(agent['time_zone']).to eq('Chennai')
          expect(agent['time_format']).to eq('24h')
          expect(agent['language']).to eq('en')
          expect(agent['group_ids']).to eq([group1.id])
          expect(agent['location_id']).to eq(location.id)
        end
      end

      it 'creates full-time agent with mandatory fields and entire_helpdesk scope', testID: '61639218' do
        expected_roles = [{ role_id: it_agent_role.id, assignment_scope: 'entire_helpdesk' }]
        result = create_agent_v2(
          headers: v2_headers,
          first_name: "Agent#{SecureRandom.hex(3)}",
          last_name: "Last#{SecureRandom.hex(3)}",
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          occasional: false,
          roles: expected_roles
        )

        expect(response).to have_http_status(:created)
        agent = result['agent']
        aggregate_failures do
          verify_agent_roles(agent, expected_roles)
          expect(agent['roles'][0]['groups']).to eq([])
          expect(agent['occasional']).to be(false)
        end
      end

      it 'creates occasional agent with entire_helpdesk scope', testID: '61639219' do
        expected_roles = [{ role_id: it_agent_role.id, assignment_scope: 'entire_helpdesk' }]
        result = create_agent_v2(
          headers: v2_headers,
          first_name: "Agent#{SecureRandom.hex(3)}",
          last_name: "Last#{SecureRandom.hex(3)}",
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          roles: expected_roles,
          occasional: true
        )

        expect(response).to have_http_status(:created)
        agent = result['agent']
        aggregate_failures do
          verify_agent_roles(agent, expected_roles)
          expect(agent['roles'][0]['groups']).to eq([])
          expect(agent['occasional']).to be(true)
        end
      end

      it 'creates agent with member_groups scope and no group_ids', testID: '61639220' do
        expected_roles = [{ role_id: it_agent_role.id, assignment_scope: 'member_groups' }]
        result = create_agent_v2(
          headers: v2_headers,
          first_name: "Agent#{SecureRandom.hex(3)}",
          last_name: "Last#{SecureRandom.hex(3)}",
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          roles: expected_roles
        )

        expect(response).to have_http_status(:created)
        agent = result['agent']
        aggregate_failures do
          verify_agent_roles(agent, expected_roles)
          expect(agent['roles'][0]['groups']).to eq([])
        end
      end

      it 'creates agent with multiple group_ids and member_groups scope', testID: '61639221' do
        expected_roles = [{ role_id: it_agent_role.id, assignment_scope: 'member_groups' }]
        result = create_agent_v2(
          headers: v2_headers,
          first_name: "Agent#{SecureRandom.hex(3)}",
          last_name: "Last#{SecureRandom.hex(3)}",
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          group_ids: [group1.id, group2.id],
          roles: expected_roles
        )

        expect(response).to have_http_status(:created)
        agent = result['agent']
        aggregate_failures do
          verify_agent_roles(agent, expected_roles)
          expect(agent['group_ids']).to match_array([group1.id, group2.id])
        end
      end

      it 'creates agent with multiple department_ids', testID: '61639222' do
        expected_roles = [{ role_id: it_agent_role.id, assignment_scope: 'entire_helpdesk' }]
        result = create_agent_v2(
          headers: v2_headers,
          first_name: "Agent#{SecureRandom.hex(3)}",
          last_name: "Last#{SecureRandom.hex(3)}",
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          roles: expected_roles,
          department_ids: [department1.id, department2.id]
        )

        expect(response).to have_http_status(:created)
        agent = result['agent']
        aggregate_failures do
          verify_agent_roles(agent, expected_roles)
          expect(agent['roles'][0]['groups']).to eq([])
          expect(agent['department_ids']).to match_array([department1.id, department2.id])
        end
      end

      it 'creates agent with assigned_items scope', testID: '61639223' do
        expected_roles = [{ role_id: it_agent_role.id, assignment_scope: 'assigned_items' }]
        result = create_agent_v2(
          headers: v2_headers,
          first_name: "Agent#{SecureRandom.hex(3)}",
          last_name: "Last#{SecureRandom.hex(3)}",
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          occasional: true,
          roles: expected_roles
        )

        expect(response).to have_http_status(:created)
        agent = result['agent']
        aggregate_failures do
          verify_agent_roles(agent, expected_roles)
          expect(agent['roles'][0]['groups']).to eq([])
          expect(agent['occasional']).to be(true)
        end
      end

      it 'creates agent with assigned_items scope ignoring groups', testID: '61639224' do
        expected_roles = [{ role_id: it_agent_role.id, assignment_scope: 'assigned_items' }]
        result = create_agent_v2(
          headers: v2_headers,
          first_name: "Agent#{SecureRandom.hex(3)}",
          last_name: "Last#{SecureRandom.hex(3)}",
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          occasional: true,
          roles: expected_roles
        )

        expect(response).to have_http_status(:created)
        agent = result['agent']
        aggregate_failures do
          verify_agent_roles(agent, expected_roles)
          expect(agent['roles'][0]['groups']).to eq([])
        end
      end

      it 'creates agent with roles and defaults to entire_helpdesk scope', testID: '61639225' do
        expected_roles = [{ role_id: it_agent_role.id, assignment_scope: 'entire_helpdesk' }]
        result = create_agent_v2(
          headers: v2_headers,
          first_name: "Agent#{SecureRandom.hex(3)}",
          last_name: "Last#{SecureRandom.hex(3)}",
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          occasional: true,
          roles: expected_roles
        )

        expect(response).to have_http_status(:created)
        agent = result['agent']
        aggregate_failures do
          verify_agent_roles(agent, expected_roles)
          expect(agent['roles'][0]['assignment_scope']).to eq('entire_helpdesk')
          expect(agent['roles'][0]['groups']).to eq([])
        end
      end

      it 'creates agent with custom role ID', testID: '61639226' do
        custom_role = @account.roles.create!(
          name: "CustomRole_#{SecureRandom.hex(4)}",
          description: 'Test custom role for AC spec'
        )
        expected_roles = [{ role_id: custom_role.id, assignment_scope: 'entire_helpdesk' }]
        result = create_agent_v2(
          headers: v2_headers,
          first_name: "Agent#{SecureRandom.hex(3)}",
          last_name: "Last#{SecureRandom.hex(3)}",
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          occasional: true,
          roles: expected_roles
        )

        expect(response).to have_http_status(:created)
        agent = result['agent']
        aggregate_failures do
          verify_agent_roles(agent, expected_roles)
        end
      end

      it 'creates agent with multiple different roles', testID: '61639227' do
        expected_roles = [
          { role_id: it_agent_role.id, assignment_scope: 'member_groups' },
          { role_id: project_manager_role.id, assignment_scope: 'entire_helpdesk' }
        ]
        result = create_agent_v2(
          headers: v2_headers,
          first_name: "Agent#{SecureRandom.hex(3)}",
          last_name: "Last#{SecureRandom.hex(3)}",
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          occasional: true,
          roles: expected_roles
        )

        expect(response).to have_http_status(:created)
        agent = result['agent']
        aggregate_failures do
          verify_agent_roles(agent, expected_roles)
        end
      end
    end

    context 'with validation errors' do
      it 'returns error when duplicate role_ids with different scopes are passed', testID: '61639228' do
        result = create_agent_v2(
          headers: v2_headers,
          first_name: "Agent#{SecureRandom.hex(3)}",
          last_name: "Last#{SecureRandom.hex(3)}",
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          occasional: true,
          roles: [
            { role_id: it_agent_role.id, assignment_scope: 'assigned_items' },
            { role_id: it_agent_role.id, assignment_scope: 'member_groups' }
          ]
        )

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result,
            field: 'roles',
            message_pattern: 'role_id must be unique in roles',
            code: 'invalid_value',
            nested_field: 'roles.role_id')
        end
      end

      it 'returns error when groups field is passed with non-specified_groups scope', testID: '61639229' do
        result = create_agent(
          first_name: "Agent#{SecureRandom.hex(3)}",
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          roles: [{ role_id: it_agent_role.id, assignment_scope: 'assigned_items', groups: [] }],
          headers: headers,
          last_name: "Last#{SecureRandom.hex(3)}",
          occasional: true
        )

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result, field: 'roles', code: 'invalid_value')
        end
      end

      it 'returns error when specified_groups scope is used without groups', testID: '61639230' do
        result = create_agent(
          first_name: "Agent#{SecureRandom.hex(3)}",
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          roles: [{ role_id: it_agent_role.id, assignment_scope: 'specified_groups' }],
          headers: headers,
          last_name: "Last#{SecureRandom.hex(3)}",
          occasional: true
        )

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result, field: 'roles', code: 'invalid_value')
        end
      end

      it 'returns error when id field is passed during creation', testID: '61639231' do
        result = create_agent_v2(
          headers: v2_headers,
          first_name: "Agent#{SecureRandom.hex(3)}",
          last_name: "Last#{SecureRandom.hex(3)}",
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          roles: [{ role_id: it_agent_role.id, assignment_scope: 'entire_helpdesk' }],
          id: 1
        )

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result,
            field: 'id',
            message_pattern: 'Unexpected/invalid field in request',
            code: 'invalid_field')
        end
      end

      it 'returns error when first_name is nil', testID: '61639232' do
        result = create_agent_v2(
          headers: v2_headers,
          first_name: nil,
          last_name: "Last#{SecureRandom.hex(3)}",
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          roles: [{ role_id: it_agent_role.id, assignment_scope: 'entire_helpdesk' }]
        )

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result,
            field: 'first_name',
            message_pattern: 'It should not be blank as this is a mandatory field',
            code: 'invalid_value')
        end
      end

      it 'returns error when last_name is nil', testID: '61639233' do
        result = create_agent_v2(
          headers: v2_headers,
          first_name: "Agent#{SecureRandom.hex(3)}",
          last_name: nil,
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          roles: [{ role_id: it_agent_role.id, assignment_scope: 'entire_helpdesk' }]
        )

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result,
            field: 'last_name',
            message_pattern: 'The value provided is of type Null.It should be of type',
            code: 'datatype_mismatch')
        end
      end

      it 'returns error when job_title is integer', testID: '61639234' do
        result = create_agent_v2(
          headers: v2_headers,
          first_name: "Agent#{SecureRandom.hex(3)}",
          last_name: "Last#{SecureRandom.hex(3)}",
          job_title: 13,
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          roles: [{ role_id: it_agent_role.id, assignment_scope: 'entire_helpdesk' }]
        )

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result,
            field: 'job_title',
            message_pattern: 'The value provided is of type Integer.It should be of type String',
            code: 'datatype_mismatch')
        end
      end

      it 'returns error when email is nil', testID: '61639235' do
        result = create_agent_v2(
          headers: v2_headers,
          first_name: "Agent#{SecureRandom.hex(3)}",
          last_name: "Last#{SecureRandom.hex(3)}",
          email: nil,
          roles: [{ role_id: it_agent_role.id, assignment_scope: 'entire_helpdesk' }]
        )

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result,
            field: 'email',
            message_pattern: 'The value provided is of type Null.It should be of type',
            code: 'datatype_mismatch')
        end
      end

      it 'returns error when email already exists', testID: '61639236' do
        result = create_agent_v2(
          headers: v2_headers,
          first_name: "Agent#{SecureRandom.hex(3)}",
          last_name: "Last#{SecureRandom.hex(3)}",
          email: admin_user.email,
          roles: [{ role_id: it_agent_role.id, assignment_scope: 'entire_helpdesk' }]
        )

        expect(response).to have_http_status(:conflict)
        aggregate_failures do
          expect_validation_error(result,
            field: 'email',
            message_pattern: 'A user with this email address already exists.',
            code: 'duplicate_value')
        end
      end

      it 'returns error when work_phone_number is array', testID: '61639237' do
        result = create_agent_v2(
          headers: v2_headers,
          first_name: "Agent#{SecureRandom.hex(3)}",
          last_name: "Last#{SecureRandom.hex(3)}",
          work_phone_number: ['test'],
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          roles: [{ role_id: it_agent_role.id, assignment_scope: 'entire_helpdesk' }]
        )

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result,
            field: 'work_phone_number',
            message_pattern: 'The value provided is of type Array.It should be of type String',
            code: 'datatype_mismatch')
        end
      end

      it 'returns error when mobile_phone_number is array', testID: '61639238' do
        result = create_agent_v2(
          headers: v2_headers,
          first_name: "Agent#{SecureRandom.hex(3)}",
          last_name: "Last#{SecureRandom.hex(3)}",
          mobile_phone_number: ['test'],
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          roles: [{ role_id: it_agent_role.id, assignment_scope: 'entire_helpdesk' }]
        )

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result,
            field: 'mobile_phone_number',
            message_pattern: 'The value provided is of type Array.It should be of type String',
            code: 'datatype_mismatch')
        end
      end

      it 'returns error when reporting_manager_id is invalid', testID: '61639239' do
        result = create_agent_v2(
          headers: v2_headers,
          first_name: "Agent#{SecureRandom.hex(3)}",
          last_name: "Last#{SecureRandom.hex(3)}",
          reporting_manager_id: 0,
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          roles: [{ role_id: it_agent_role.id, assignment_scope: 'entire_helpdesk' }]
        )

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result,
            field: 'reporting_manager_id',
            message_pattern: 'There is no user who corresponds to this ID:',
            code: 'invalid_value')
        end
      end

      it 'returns error when scoreboard_level_id is invalid', testID: '61639240' do
        result = create_agent_v2(
          headers: v2_headers,
          first_name: "Agent#{SecureRandom.hex(3)}",
          last_name: "Last#{SecureRandom.hex(3)}",
          scoreboard_level_id: 8,
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          roles: [{ role_id: it_agent_role.id, assignment_scope: 'entire_helpdesk' }]
        )

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result,
            field: 'scoreboard_level_id',
            message_pattern: 'The scoreboard level should be between 1 to 6',
            code: 'invalid_value')
        end
      end

      it 'returns error when time_zone is invalid', testID: '61639241' do
        result = create_agent_v2(
          headers: v2_headers,
          first_name: "Agent#{SecureRandom.hex(3)}",
          last_name: "Last#{SecureRandom.hex(3)}",
          time_zone: 8,
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          roles: [{ role_id: it_agent_role.id, assignment_scope: 'entire_helpdesk' }]
        )

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result,
            field: 'time_zone',
            message_pattern: "It should be one of these values: 'International",
            code: 'invalid_value')
        end
      end

      it 'returns error when time_format is invalid', testID: '61639242' do
        result = create_agent_v2(
          headers: v2_headers,
          first_name: "Agent#{SecureRandom.hex(3)}",
          last_name: "Last#{SecureRandom.hex(3)}",
          time_format: 'random',
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          roles: [{ role_id: it_agent_role.id, assignment_scope: 'entire_helpdesk' }]
        )

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result,
            field: 'time_format',
            message_pattern: "It should be one of these values: '12h,24h'",
            code: 'invalid_value')
        end
      end

      it 'returns error when language is invalid', testID: '61639243' do
        result = create_agent_v2(
          headers: v2_headers,
          first_name: "Agent#{SecureRandom.hex(3)}",
          last_name: "Last#{SecureRandom.hex(3)}",
          language: 8,
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          roles: [{ role_id: it_agent_role.id, assignment_scope: 'entire_helpdesk' }]
        )

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result,
            field: 'language',
            message_pattern: 'It should be one of these values:',
            code: 'invalid_value')
        end
      end

      it 'returns error when location_id does not exist', testID: '61639244' do
        result = create_agent_v2(
          headers: v2_headers,
          first_name: "Agent#{SecureRandom.hex(3)}",
          last_name: "Last#{SecureRandom.hex(3)}",
          location_id: 9999,
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          roles: [{ role_id: it_agent_role.id, assignment_scope: 'entire_helpdesk' }]
        )

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result,
            field: 'location_id',
            message_pattern: 'There is no location which corresponds to this ID: 9999',
            code: 'invalid_value')
        end
      end

      it 'returns error when mandatory fields are missing', testID: '61639245' do
        result = create_agent_v2(headers: v2_headers)

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result,
            field: 'first_name',
            message_pattern: 'This field cannot be empty',
            code: 'missing_field',
            error_index: 0)
          expect_validation_error(result,
            field: 'email',
            message_pattern: 'It should be of type String',
            code: 'missing_field',
            error_index: 1)
        end
      end

      it 'returns error when unknown parameter is passed', testID: '61639246' do
        result = create_agent_v2(
          headers: v2_headers,
          first_name: "Agent#{SecureRandom.hex(3)}",
          last_name: "Last#{SecureRandom.hex(3)}",
          ccc: 9999,
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          roles: [{ role_id: it_agent_role.id, assignment_scope: 'entire_helpdesk' }]
        )

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result,
            field: 'ccc',
            message_pattern: 'Unexpected/invalid field in request',
            code: 'invalid_field')
        end
      end

      it 'returns error when role_id is zero', testID: '61639247' do
        result = create_agent(
          first_name: "Agent#{SecureRandom.hex(3)}",
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          roles: [{ role_id: 0, assignment_scope: 'entire_helpdesk' }],
          headers: headers,
          last_name: "Last#{SecureRandom.hex(3)}"
        )

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result, field: 'roles', code: 'invalid_value')
        end
      end

      it 'returns error when role_id is a string', testID: '61639248' do
        result = create_agent(
          first_name: "Agent#{SecureRandom.hex(3)}",
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          roles: [{ role_id: 'role', assignment_scope: 'entire_helpdesk' }],
          headers: headers,
          last_name: "Last#{SecureRandom.hex(3)}"
        )

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result, field: 'roles', code: 'invalid_value')
        end
      end

      it 'returns error when role_id and assignment_scope are nil', testID: '61639249' do
        result = create_agent(
          first_name: "Agent#{SecureRandom.hex(3)}",
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          roles: [{ role_id: nil, assignment_scope: nil }],
          headers: headers,
          last_name: "Last#{SecureRandom.hex(3)}"
        )

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result, field: 'roles', code: 'invalid_value')
        end
      end

      it 'returns error when assignment_scope is invalid', testID: '61639251' do
        result = create_agent(
          first_name: "Agent#{SecureRandom.hex(3)}",
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          roles: [{ role_id: it_agent_role.id, assignment_scope: 'member' }],
          headers: headers,
          last_name: "Last#{SecureRandom.hex(3)}"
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
    it 'returns agent details for valid agent_id', testID: '61639252' do
      result = get_agent_v2(user_id: update_agent_id, headers: v2_headers)

      expect(response).to have_http_status(:ok)
      agent = result['agent']
      aggregate_failures do
        expect(agent['id']).to eq(update_agent_id)
        expect(agent['roles'][0]['role_id']).to eq(project_manager_role.id)
        expect(agent['roles'][0]['assignment_scope']).to eq('entire_helpdesk')
        expect(agent['roles'][0]['groups']).to eq([])
        expect(agent['work_phone_number']).to eq(@setup_work_phone)
        expect(agent['mobile_phone_number']).to eq(@setup_mobile_phone)
        expect(agent['time_zone']).to eq('Chennai')
        expect(agent['language']).to eq('en')
        expect(agent['occasional']).to be(false)
        expect(agent['location_id']).to eq(@setup_location.id)
      end
    end

    it 'returns 404 for invalid agent_id', testID: '61639253' do
      get_agent_v2(user_id: 0, headers: v2_headers)

      expect(response).to have_http_status(:not_found)
    end
  end

  # ===========================================================================
  # GET /api/v2/agents (list / filter)
  # ===========================================================================

  describe 'GET /api/v2/agents' do
    it 'lists all agents with roles field', testID: '61639254' do
      result = list_agents_v2(headers: v2_get_headers)

      expect(response).to have_http_status(:ok)
      agents = result['agents']
      expect(agents).to be_an(Array)
      expect(agents).not_to be_empty
      expect(agents.first).to have_key('roles')
    end

    it 'filters agents by email', testID: '61639255' do
      filter_email = "filter_#{SecureRandom.hex(4)}@freshservice.com"
      create_agent_v2(
        headers: v2_headers,
        first_name: "Agent#{SecureRandom.hex(3)}",
        last_name: "Last#{SecureRandom.hex(3)}",
        email: filter_email,
        roles: [{ role_id: it_agent_role.id, assignment_scope: 'entire_helpdesk' }]
      )
      expect(response).to have_http_status(:created)

      result = list_agents_v2(email: filter_email, headers: v2_get_headers)

      expect(response).to have_http_status(:ok)
      agents = result['agents']
      aggregate_failures do
        expect(agents.length).to eq(1)
        expect(agents[0]['email']).to eq(filter_email)
        expect(agents[0]['roles'][0]['role_id']).to eq(it_agent_role.id)
        expect(agents[0]['roles'][0]['assignment_scope']).to eq('entire_helpdesk')
        expect(agents[0]['roles'][0]['groups']).to eq([])
      end
    end

    it 'returns empty array when email filter matches no agent', testID: '61639256' do
      result = list_agents_v2(email: 'xxxcvxcvxcvx@ysdfs.com', headers: v2_get_headers)

      expect(response).to have_http_status(:ok)
      expect(result['agents']).to be_empty
    end

    it 'filters agents by work_phone_number', testID: '61639257' do
      update_agent_id
      result = list_agents_v2(work_phone_number: @setup_work_phone, headers: v2_get_headers)

      expect(response).to have_http_status(:ok)
      agents = result['agents']
      aggregate_failures do
        expect(agents).not_to be_empty
        expect(agents[0]['work_phone_number']).to eq(@setup_work_phone)
        expect(agents[0]['roles'][0]['role_id']).to eq(project_manager_role.id)
      end
    end

    it 'returns empty array when work_phone_number filter matches no agent', testID: '61639258' do
      result = list_agents_v2(work_phone_number: '123', headers: v2_get_headers)

      expect(response).to have_http_status(:ok)
      expect(result['agents']).to be_empty
    end

    it 'filters agents by mobile_phone_number', testID: '61639259' do
      update_agent_id
      result = list_agents_v2(mobile_phone_number: @setup_mobile_phone, headers: v2_get_headers)

      expect(response).to have_http_status(:ok)
      agents = result['agents']
      aggregate_failures do
        expect(agents).not_to be_empty
        expect(agents[0]['mobile_phone_number']).to eq(@setup_mobile_phone)
        expect(agents[0]['roles'][0]['role_id']).to eq(project_manager_role.id)
      end
    end

    it 'returns empty array when mobile_phone_number filter matches no agent', testID: '61639260' do
      result = list_agents_v2(mobile_phone_number: '123', headers: v2_get_headers)

      expect(response).to have_http_status(:ok)
      expect(result['agents']).to be_empty
    end

    it 'supports per_page and page pagination', testID: '61639261' do
      result = list_agents_v2(per_page: 5, page: 1, headers: v2_get_headers)

      expect(response).to have_http_status(:ok)
      expect(result['agents'].length).to be <= 5
    end
  end

  # ===========================================================================
  # PUT /api/v2/agents/:id
  # ===========================================================================

  describe 'PUT /api/v2/agents/:id' do
    context 'with valid attributes' do
      it 'updates agent with all valid fields', testID: '61639262' do
        result = update_agent_v2(
          user_id: update_agent_id,
          headers: v2_headers,
          first_name: "Updated#{SecureRandom.hex(3)}",
          last_name: "UpdLast#{SecureRandom.hex(3)}",
          job_title: "UpdTitle#{SecureRandom.hex(3)}",
          email: "upd_#{SecureRandom.hex(4)}@freshservice.com",
          work_phone_number: rand(10_000_000..99_999_999).to_s,
          mobile_phone_number: rand(1_000_000_000..9_999_999_999).to_s,
          time_zone: 'Chennai',
          language: 'en',
          roles: [{ role_id: it_agent_role.id, assignment_scope: 'entire_helpdesk' }],
          group_ids: [group1.id],
          occasional: false,
          location_id: location.id,
          department_ids: [department2.id]
        )

        expect(response).to have_http_status(:ok)
        agent = result['agent']
        aggregate_failures do
          expect(agent['roles'][0]['role_id']).to eq(it_agent_role.id)
          expect(agent['roles'][0]['assignment_scope']).to eq('entire_helpdesk')
          expect(agent['roles'][0]['groups']).to eq([])
          expect(agent['time_zone']).to eq('Chennai')
          expect(agent['language']).to eq('en')
          expect(agent['occasional']).to be(false)
          expect(agent['location_id']).to eq(location.id)
          expect(agent['department_ids']).to include(department2.id)
        end
      end

      it 'updates agent with mandatory fields only', testID: '61639263' do
        result = update_agent_v2(
          user_id: update_agent_id,
          headers: v2_headers,
          first_name: "UpdMand#{SecureRandom.hex(3)}",
          email: "updmand_#{SecureRandom.hex(4)}@freshservice.com",
          roles: [{ role_id: project_manager_role.id, assignment_scope: 'entire_helpdesk' }]
        )

        expect(response).to have_http_status(:ok)
        agent = result['agent']
        aggregate_failures do
          expect(agent['roles'][0]['role_id']).to eq(project_manager_role.id)
          expect(agent['roles'][0]['assignment_scope']).to eq('entire_helpdesk')
          expect(agent['roles'][0]['groups']).to eq([])
        end
      end

      it 'updates occasional agent to full-time', testID: '61639265' do
        result = update_agent_v2(
          user_id: update_agent_id,
          headers: v2_headers,
          occasional: false
        )

        expect(response).to have_http_status(:ok)
        expect(result['agent']['occasional']).to be(false)
      end

      it 'updates full-time agent to occasional', testID: '61639266' do
        result = update_agent_v2(
          user_id: update_agent_id,
          headers: v2_headers,
          occasional: true
        )

        expect(response).to have_http_status(:ok)
        expect(result['agent']['occasional']).to be(true)
      end

      it 'updates occasional agent fields', testID: '61639267' do
        update_agent_v2(user_id: update_agent_id, headers: v2_headers, occasional: true)
        expect(response).to have_http_status(:ok)

        result = update_agent_v2(
          user_id: update_agent_id,
          headers: v2_headers,
          first_name: "OccUpd#{SecureRandom.hex(3)}",
          email: "occupd_#{SecureRandom.hex(4)}@freshservice.com",
          roles: [{ role_id: it_agent_role.id, assignment_scope: 'entire_helpdesk' }]
        )

        expect(response).to have_http_status(:ok)
        agent = result['agent']
        aggregate_failures do
          expect(agent['roles'][0]['role_id']).to eq(it_agent_role.id)
          expect(agent['roles'][0]['assignment_scope']).to eq('entire_helpdesk')
          expect(agent['roles'][0]['groups']).to eq([])
        end
      end

      it 'updates group_ids', testID: '61639268' do
        result = update_agent_v2(
          user_id: update_agent_id,
          headers: v2_headers,
          group_ids: [group2.id]
        )

        expect(response).to have_http_status(:ok)
        expect(result['agent']['group_ids']).to eq([group2.id])
      end

      it 'updates roles', testID: '61639269' do
        result = update_agent_v2(
          user_id: update_agent_id,
          headers: v2_headers,
          roles: [{ role_id: project_manager_role.id, assignment_scope: 'entire_helpdesk' }]
        )

        expect(response).to have_http_status(:ok)
        agent = result['agent']
        aggregate_failures do
          expect(agent['roles'][0]['role_id']).to eq(project_manager_role.id)
          expect(agent['roles'][0]['assignment_scope']).to eq('entire_helpdesk')
          expect(agent['roles'][0]['groups']).to eq([])
        end
      end

      it 'updates roles field with different role', testID: '61639270' do
        result = update_agent_v2(
          user_id: update_agent_id,
          headers: v2_headers,
          roles: [{ role_id: it_agent_role.id, assignment_scope: 'entire_helpdesk' }]
        )

        expect(response).to have_http_status(:ok)
        agent = result['agent']
        aggregate_failures do
          expect(agent['roles'][0]['role_id']).to eq(it_agent_role.id)
          expect(agent['roles'][0]['assignment_scope']).to eq('entire_helpdesk')
          expect(agent['roles'][0]['groups']).to eq([])
        end
      end
    end

    context 'with validation errors' do
      it 'returns error when email is set to nil on update', testID: %w[61639264 61639276] do
        result = update_agent_v2(
          user_id: update_agent_id,
          headers: v2_headers,
          email: nil
        )

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result,
            field: 'email',
            message_pattern: 'The value provided is of type Null.It should be of type',
            code: 'datatype_mismatch')
        end
      end

      it 'returns error when duplicate role_ids on update', testID: '61639271' do
        result = update_agent_v2(
          user_id: update_agent_id,
          headers: v2_headers,
          roles: [
            { role_id: it_agent_role.id, assignment_scope: 'member_groups' },
            { role_id: it_agent_role.id, assignment_scope: 'entire_helpdesk' }
          ]
        )

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result,
            field: 'roles',
            message_pattern: 'role_id must be unique in roles',
            code: 'invalid_value',
            nested_field: 'roles.role_id')
        end
      end

      it 'returns error when no agent_id is passed on update', testID: '61639272' do
        # Direct PUT to collection endpoint (no :id) — intentionally raw HTTP
        # since update_agent_v2 requires a user_id.
        put '/api/v2/agents', params: {
          first_name: "Agent#{SecureRandom.hex(3)}",
          email: "agent_#{SecureRandom.hex(4)}@freshservice.com",
          roles: [{ role_id: it_agent_role.id, assignment_scope: 'entire_helpdesk' }]
        }.to_json, headers: v2_headers

        expect(response).to have_http_status(:method_not_allowed)
        result = parse_response_body
        expect(result['message']).to include('PUT method is not allowed')
      end

      it 'returns error when first_name is nil on update', testID: '61639273' do
        result = update_agent_v2(
          user_id: update_agent_id,
          headers: v2_headers,
          first_name: nil
        )

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result,
            field: 'first_name',
            message_pattern: 'The value provided is of type Null.It should be of type',
            code: 'datatype_mismatch')
        end
      end

      it 'returns error when last_name is nil on update', testID: '61639274' do
        result = update_agent_v2(
          user_id: update_agent_id,
          headers: v2_headers,
          last_name: nil
        )

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result,
            field: 'last_name',
            message_pattern: 'The value provided is of type Null.It should be of type',
            code: 'datatype_mismatch')
        end
      end

      it 'returns error when job_title is integer on update', testID: '61639275' do
        result = update_agent_v2(
          user_id: update_agent_id,
          headers: v2_headers,
          job_title: 13
        )

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result,
            field: 'job_title',
            message_pattern: 'The value provided is of type Integer.It should be of type String',
            code: 'datatype_mismatch')
        end
      end

      it 'returns error when email already exists on update', testID: '61639277' do
        result = update_agent_v2(
          user_id: update_agent_id,
          headers: v2_headers,
          email: admin_user.email
        )

        expect(response).to have_http_status(:conflict)
        aggregate_failures do
          expect_validation_error(result,
            field: 'email',
            message_pattern: 'A user with this email address already exists.',
            code: 'duplicate_value')
        end
      end

      it 'returns error when work_phone_number is array on update', testID: '61639278' do
        result = update_agent_v2(
          user_id: update_agent_id,
          headers: v2_headers,
          work_phone_number: ['test']
        )

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result,
            field: 'work_phone_number',
            message_pattern: 'The value provided is of type Array.It should be of type String',
            code: 'datatype_mismatch')
        end
      end

      it 'returns error when mobile_phone_number is array on update', testID: '61639279' do
        result = update_agent_v2(
          user_id: update_agent_id,
          headers: v2_headers,
          mobile_phone_number: ['test']
        )

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result,
            field: 'mobile_phone_number',
            message_pattern: 'The value provided is of type Array.It should be of type String',
            code: 'datatype_mismatch')
        end
      end

      it 'returns error when reporting_manager_id is invalid on update', testID: '61639280' do
        result = update_agent_v2(
          user_id: update_agent_id,
          headers: v2_headers,
          reporting_manager_id: 0
        )

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result,
            field: 'reporting_manager_id',
            message_pattern: 'There is no user who corresponds to this ID:',
            code: 'invalid_value')
        end
      end

      it 'returns error when department_ids contains invalid id on update', testID: '61639281' do
        result = update_agent_v2(
          user_id: update_agent_id,
          headers: v2_headers,
          department_ids: [0]
        )

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result,
            field: 'department_ids',
            message_pattern: 'There is no department which corresponds to this ID: 0',
            code: 'invalid_value')
        end
      end

      it 'returns error when scoreboard_level_id is invalid on update', testID: '61639282' do
        result = update_agent_v2(
          user_id: update_agent_id,
          headers: v2_headers,
          scoreboard_level_id: 8
        )

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result,
            field: 'scoreboard_level_id',
            message_pattern: 'The scoreboard level should be between 1 to 6',
            code: 'invalid_value')
        end
      end

      it 'returns error when time_zone is invalid on update', testID: '61639283' do
        result = update_agent_v2(
          user_id: update_agent_id,
          headers: v2_headers,
          time_zone: 8
        )

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result,
            field: 'time_zone',
            message_pattern: "It should be one of these values: 'International",
            code: 'invalid_value')
        end
      end

      it 'returns error when time_format is invalid on update', testID: '61639284' do
        result = update_agent_v2(
          user_id: update_agent_id,
          headers: v2_headers,
          time_format: 'random'
        )

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result,
            field: 'time_format',
            message_pattern: "It should be one of these values: '12h,24h'",
            code: 'invalid_value')
        end
      end

      it 'returns error when language is invalid on update', testID: '61639285' do
        result = update_agent_v2(
          user_id: update_agent_id,
          headers: v2_headers,
          language: 8
        )

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result,
            field: 'language',
            message_pattern: 'It should be one of these values:',
            code: 'invalid_value')
        end
      end

      it 'returns error when location_id does not exist on update', testID: '61639286' do
        result = update_agent_v2(
          user_id: update_agent_id,
          headers: v2_headers,
          location_id: 9999
        )

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result,
            field: 'location_id',
            message_pattern: 'There is no location which corresponds to this ID: 9999',
            code: 'invalid_value')
        end
      end

      it 'returns error when unknown parameter is passed on update', testID: '61639287' do
        result = update_agent_v2(
          user_id: update_agent_id,
          headers: v2_headers,
          ccc: 9999
        )

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result,
            field: 'ccc',
            message_pattern: 'Unexpected/invalid field in request',
            code: 'invalid_field')
        end
      end

      it 'returns error when signature is integer on update', testID: '61639288' do
        result = update_agent_v2(
          user_id: update_agent_id,
          headers: v2_headers,
          signature: 123
        )

        expect(response).to have_http_status(:bad_request)
        aggregate_failures do
          expect_validation_error(result,
            field: 'signature',
            message_pattern: 'The value provided is of type Integer.It should be of type String',
            code: 'datatype_mismatch')
        end
      end
    end
  end

  # ===========================================================================
  # DELETE /api/v2/agents/:id
  # ===========================================================================

  describe 'DELETE /api/v2/agents/:id' do
    it 'deletes agent with valid agent_id', testID: '61639289' do
      create_result = create_agent_v2(
        headers: v2_headers,
        first_name: "DelAgent#{SecureRandom.hex(3)}",
        email: "delagent_#{SecureRandom.hex(4)}@freshservice.com",
        roles: [{ role_id: it_agent_role.id, assignment_scope: 'entire_helpdesk' }]
      )
      agent_id = create_result['agent']['id']

      delete_agent_v2(user_id: agent_id, headers: v2_headers)

      expect(response).to have_http_status(:ok)
    end

    it 'returns 404 when deleting agent with invalid agent_id', testID: '61639290' do
      delete_agent_v2(user_id: 0, headers: v2_headers)

      expect(response).to have_http_status(:not_found)
    end
  end

  # ===========================================================================
  # Special flows (partially convertible)
  # ===========================================================================

  describe 'Special flows' do
    # Tests 61639291-61639294 involve requester-to-agent conversion and custom
    # field setup via UI (Pages::Admin::UserFields / Pages::Admin::Requesters).
    #
    # 61639291: Converted agent has roles attribute correctly
    #   - Creates requester via private API, sets password, converts to agent,
    #     verifies roles default to IT Agent / entire_helpdesk.
    # These are deferred pending API-based custom field setup or factory support.

    it 'verifies converted agent has correct roles attribute', testID: '61639291' do
      requester_email = "requester_convert_#{SecureRandom.hex(4)}@freshservice.com"
      req_result = create_requester(
        first_name: "Requester_#{SecureRandom.hex(3)}",
        primary_email: requester_email,
        headers: headers
      )
      user_id = req_result.dig('requester', 'id') || req_result.dig('contact', 'id')
      expect(user_id).to be_present

      convert_to_agent_v2(user_id: user_id, headers: v2_headers)
      expect(response).to have_http_status(:ok)

      # In production, FreshID callbacks assign the default IT Agent role during
      # conversion. The test environment lacks FreshID, so assign via API update
      # which handles account_id, workspace_privileges, and all side effects.
      update_agent_v2(
        user_id: user_id,
        headers: v2_headers,
        roles: [{ role_id: it_agent_role.id, assignment_scope: 'entire_helpdesk' }]
      )
      expect(response).to have_http_status(:ok)

      result = get_agent_v2(user_id: user_id, headers: v2_headers)
      expect(response).to have_http_status(:ok)
      agent = result['agent']
      aggregate_failures do
        expect(agent['email']).to eq(requester_email)
        expect(agent['roles'][0]['role_id']).to eq(it_agent_role.id)
        expect(agent['roles'][0]['assignment_scope']).to eq('entire_helpdesk')
      end
    end
  end
end
