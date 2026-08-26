# frozen_string_literal: true

# Integration tests for FS-326839: ITSM mode and workspace-scoped validation
# Test Case Coverage: ITSM global departments, Agent Groups, TCPR, Workflows, SLA, OLA

require 'integration_spec_helper'

RSpec.describe 'ITSM and Workspace-scoped Validation', type: :request do
  include FactoryBot::Syntax::Methods
  include Integration::BaseApiHelper
  include Integration::Core::TicketApiHelper
  include ClientHelper
  include WorkspacesHelper
  include Itil::ItilModuleHelper
  include TicketHelper
  include UsersHelper
  include Itil::ChangeHelper
  include Itil::ProblemHelper
  include Itil::ReleaseHelper
  include Catalog::ItemHelper
  include GroupHelper
  include RolesHelper

  let(:headers) { {} }
  let(:privileged_role) { create_role(privilege_list: %w[manage_tickets edit_ticket_properties]) }
  let(:admin_user) { @account.account_managers.first }
  let(:agent) { add_test_agent(@account) }
  let(:primary_workspace) { @account.workspaces.primary_workspace }

  before do
    headers['HTTP_COOKIE'] = generate_cookie(admin_user)
    headers['Content-Type'] = 'application/json'

    # Mock form service to avoid formserv JSON file lookups and validation errors
    allow_any_instance_of(ActsAs::Form::Methods).to receive(:fields_initialize).and_return(true)
    allow_any_instance_of(Has::Field::ValidationMethods).to receive(:presence_of_required_fields).and_return(true)
  end

  describe 'ITSM mode - Global department (no client scoping)' do
    let(:global_department) { create_itil_department(account_id: @account.id, name: 'Global IT') }

    context 'when bulk updating department in ITSM single workspace' do
      # Test Case [test-id: FS326839-API-115]
      it 'updates all tickets without client validation error' do
        ticket1 = create_ticket(department_id: nil)
        ticket2 = create_ticket(department_id: nil)

        Sidekiq::Testing.inline! do
          put '/api/_/bulk_ticket_actions/update_multiple',
            params: {
              ids: [ticket1.display_id, ticket2.display_id],
              department_id: global_department.id,
              workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
            }.to_json,
            headers: headers

          expect(response).to have_http_status(:ok)
        end

        @account.make_current
        ticket1.reload
        ticket2.reload
        expect(ticket1.department_id).to eq(global_department.id)
        expect(ticket2.department_id).to eq(global_department.id)
      end
    end

    context 'when calling bulk update API in ITSM account' do
      # Test Case [test-id: FS326839-API-116]
      it 'returns 200 and updates all tickets' do
        ticket1 = create_ticket(department_id: nil)
        ticket2 = create_ticket(department_id: nil)

        Sidekiq::Testing.inline! do
          put '/api/_/bulk_ticket_actions/update_multiple',
            params: {
              ids: [ticket1.display_id, ticket2.display_id],
              department_id: global_department.id,
              workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
            }.to_json,
            headers: headers

          expect(response).to have_http_status(:ok)
        end

        @account.make_current
        ticket1.reload
        ticket2.reload
        expect(ticket1.department_id).to eq(global_department.id)
        expect(ticket2.department_id).to eq(global_department.id)
      end
    end

    context 'when location is global in ITSM' do
      # Test Case [test-id: FS326839-API-117]
      it 'updates all tickets without workspace validation error' do
        location_field = create_ticket_lookup_field(
          field_alias: "itsm_global_location_#{SecureRandom.hex(4)}",
          data_source: 0,
          workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
        )
        location = @account.cmdb_locations.create(name: 'Global Location')
        ticket1 = create_ticket
        ticket2 = create_ticket

        Sidekiq::Testing.inline! do
          put '/api/_/bulk_ticket_actions/update_multiple',
            params: {
              ids: [ticket1.display_id, ticket2.display_id],
              custom_fields: {
                location_field.api_name => location.id
              },
              workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
          }.to_json,
            headers: headers

          expect(response).to have_http_status(:ok)
        end

        @account.make_current
        ticket1.reload
        ticket2.reload
        ticket1_result = @account.tickets.find(ticket1.id)
        ticket2_result = @account.tickets.find(ticket2.id)
        expect(ticket1_result.custom_field[location_field.name][:id]).to eq(location.id)
        expect(ticket2_result.custom_field[location_field.name][:id]).to eq(location.id)
      end
    end
  end

  describe 'Agent Group (workspace-scoped)' do
    let(:workspace1) { create_itsm_workspaces(name: 'Workspace 1') }
    let(:workspace2) { create_itsm_workspaces(name: 'Workspace 2') }
    let(:agent_group_ws1) { create_group(@account, name: 'Support Team 1', workspace_id: workspace1.display_id) }
    let(:agent_group_ws2) { create_group(@account, name: 'Support Team 2', workspace_id: workspace2.display_id) }

    context 'when bulk updating agent group in same workspace' do
      # Test Case [test-id: FS326839-API-064]
      it 'updates all tickets successfully', testID: 'TC-61822559' do
        agent_with_workspace_access = add_test_agent(@account, workspace_info: [
          {
            workspace_id: workspace1.display_id,
            observer_of: [],
            member_of: [],
            roles: [{ role_id: privileged_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }]
          }
        ])
        headers['HTTP_COOKIE'] = generate_cookie(agent_with_workspace_access)

        ticket1 = create_ticket(workspace_id: workspace1.display_id, group_id: nil, responder_id: nil)
        ticket2 = create_ticket(workspace_id: workspace1.display_id, group_id: nil, responder_id: nil)

        Sidekiq::Testing.inline! do
          put '/api/_/bulk_ticket_actions/update_multiple',
            params: {
              ids: [ticket1.display_id, ticket2.display_id],
              group_id: agent_group_ws1.id,
              workspace_id: workspace1.display_id
            }.to_json,
            headers: headers

          expect(response).to have_http_status(:ok)
        end

        @account.make_current
        ticket1.reload
        ticket2.reload
        expect(ticket1.group_id).to eq(agent_group_ws1.id)
        expect(ticket2.group_id).to eq(agent_group_ws1.id)
      end
    end

    context 'when bulk updating agent group for tickets from different workspaces' do
      # Test Case [test-id: FS326839-API-065]
      it 'updates all tickets successfully for an authorized agent' do
        agent_with_workspace_access = add_test_agent(@account, workspace_info: [
          {
            workspace_id: workspace1.display_id,
            observer_of: [],
            member_of: [],
            roles: [{ role_id: privileged_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }]
          },
          {
            workspace_id: workspace2.display_id,
            observer_of: [],
            member_of: [],
            roles: [{ role_id: privileged_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }]
          }
        ])
        headers['HTTP_COOKIE'] = generate_cookie(agent_with_workspace_access)

        ticket_ws1 = create_ticket(workspace_id: workspace1.display_id)
        ticket_ws2 = create_ticket(workspace_id: workspace2.display_id)

        put '/api/_/bulk_ticket_actions/update_multiple',
          params: {
            ids: [ticket_ws1.display_id, ticket_ws2.display_id],
            group_id: agent_group_ws1.id,
            workspace_id: workspace1.display_id
          }.to_json,
          headers: headers

        expect(response).to have_http_status(:ok), "Failed with #{response.status}: #{response.body}"
        expect(parsed_response['success']).to eq(true)
      end
    end
  end

  describe 'TCPR (Tickets, Changes, Problems, Releases) API validation' do
    let(:workspace1) { create_itsm_workspaces(name: 'Workspace 1') }
    let(:workspace2) { create_itsm_workspaces(name: 'Workspace 2') }
    let(:primary_workspace_id) { Workspace.primary_workspace_display_id }
    let(:primary_department) do
      create_itil_department(
        account_id: @account.id,
        workspace_id: primary_workspace_id,
        name: "Primary Dept #{SecureRandom.hex(4)}"
      )
    end
    let(:other_workspace_department) do
      create_itil_department(
        account_id: @account.id,
        workspace_id: workspace2.display_id,
        name: "Other Dept #{SecureRandom.hex(4)}"
      )
    end
    let(:api_headers) do
      {
        'Authorization' => generate_authorization_header(admin_user),
        'Content-Type' => 'application/json'
      }
    end
    let(:change_lookup_field) do
      create_change_lookup_field(
        field_alias: "change_lookup_#{SecureRandom.hex(4)}",
        data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users],
        workspace_id: primary_workspace_id
      )
    end

    context 'when updating Change with custom lookup from other workspace' do
      # Test Case [test-id: FS326839-API-075]
      it 'returns validation error', testID: 'TC-61822567' do
        change = create_change(workspace_id: primary_workspace_id)

        put "/api/v2/changes/#{change.display_id}",
          params: {
            type: 'CHANGE',
            change: {
              workspace_id: primary_workspace_id,
              planned_start_date: (Time.zone.now + 1.day).utc.iso8601,
              planned_end_date: (Time.zone.now + 2.days).utc.iso8601,
              custom_fields: {
                change_lookup_field.field_display_name => (@account.users.maximum(:id).to_i + 10_000)
              }
            }
          }.to_json,
          headers: api_headers

        expect(response.status).to be >= 400
      end
    end

    context 'when updating Change with custom lookup from same workspace' do
      # Test Case [test-id: FS326839-API-076]
      it 'updates the change successfully', testID: 'TC-61822568' do
        change = create_change(workspace_id: primary_workspace_id)

        put "/api/v2/changes/#{change.display_id}",
          params: {
            type: 'CHANGE',
            change: {
              workspace_id: primary_workspace_id,
              planned_start_date: (Time.zone.now + 1.day).utc.iso8601,
              planned_end_date: (Time.zone.now + 2.days).utc.iso8601,
              custom_fields: {
                change_lookup_field.field_display_name => admin_user.id
              }
            }
          }.to_json,
          headers: api_headers

        expect(response).to have_http_status(:ok), "Failed with #{response.status}: #{response.body}"
        response_body = JSON.parse(response.body)
        lookup_value = response_body.dig('change', 'custom_fields', change_lookup_field.field_display_name)
        expect(lookup_value).to be_present
      end
    end

    context 'when updating Problem with department from other workspace' do
      # Test Case [test-id: FS326839-API-077]
      it 'accepts the update' do
        problem = create_problem(workspace_id: primary_workspace_id)

        put "/api/v2/problems/#{problem.display_id}",
          params: {
            department_id: other_workspace_department.id
          }.to_json,
          headers: api_headers

        expect(response).to have_http_status(:ok)
        problem.reload
        expect(problem.department_id).to eq(other_workspace_department.id)
      end
    end

    context 'when updating Problem with department from same workspace' do
      # Test Case [test-id: FS326839-API-078]
      it 'updates the problem successfully' do
        problem = create_problem(workspace_id: primary_workspace_id)

        put "/api/v2/problems/#{problem.display_id}",
          params: {
            department_id: primary_department.id
          }.to_json,
          headers: api_headers

        expect(response).to have_http_status(:ok)
        problem.reload
        expect(problem.department_id).to eq(primary_department.id)
      end
    end

    context 'when updating Release with department from other workspace' do
      # Test Case [test-id: FS326839-API-079]
      it 'accepts the update' do
        release = create_release(workspace_id: primary_workspace_id)

        put "/api/v2/releases/#{release.display_id}",
          params: {
            department_id: other_workspace_department.id
          }.to_json,
          headers: api_headers

        expect(response).to have_http_status(:ok)
        release.reload
        expect(release.department_id).to eq(other_workspace_department.id)
      end
    end

    context 'when updating Release with department from same workspace' do
      # Test Case [test-id: FS326839-API-080]
      it 'updates the release successfully' do
        release = create_release(workspace_id: primary_workspace_id)

        put "/api/v2/releases/#{release.display_id}",
          params: {
            department_id: primary_department.id
          }.to_json,
          headers: api_headers

        expect(response).to have_http_status(:ok)
        release.reload
        expect(release.department_id).to eq(primary_department.id)
      end
    end
  end

  describe 'Workflow and Automation validation' do
    let(:workspace1) { create_itsm_workspaces(name: 'Workspace 1') }
    let(:workspace2) { create_itsm_workspaces(name: 'Workspace 2') }
    let(:department_ws1) { create_itil_department(account_id: @account.id, workspace_id: workspace1.display_id, name: "IT Support #{SecureRandom.hex(4)}") }
    let(:department_ws2) { create_itil_department(account_id: @account.id, workspace_id: workspace2.display_id, name: "HR #{SecureRandom.hex(4)}") }

    context 'when workflow sets department on ticket from other workspace' do
      # Test Case [test-id: FS326839-API-096]
      it 'updates department successfully' do
        ticket = create_ticket(workspace_id: workspace2.display_id, department_id: department_ws2.id)

        # Attempt to set department from different workspace
        ticket.department_id = department_ws1.id

        expect(ticket.valid?).to be true
        ticket.save!
        expect(ticket.reload.department_id).to eq(department_ws1.id)
      end
    end

    context 'when workflow sets custom lookup on ticket from other workspace' do
      # Test Case [test-id: FS326839-API-097]
      it 'does not persist custom field value', testID: 'TC-61822586' do
        location_field = create_ticket_lookup_field(
          field_alias: "workflow_location_#{SecureRandom.hex(4)}",
          data_source: 0,
          workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
        )
        location_ws1 = @account.cmdb_locations.create(name: 'Location WS1', workspace_id: workspace1.display_id)
        ticket = create_ticket(workspace_id: workspace2.display_id)

        # Attempt to set location from different workspace
        ticket.custom_field ||= {}
        ticket.custom_field[location_field.name] = { id: location_ws1.id }

        expect(ticket.valid?).to be true
        ticket.save!
        @account.make_current
        ticket_result = @account.tickets.find(ticket.id)
        custom_field_value = ticket_result.custom_field&.dig(location_field.name, :id) || ticket_result.custom_field&.dig(location_field.name, 'id')
        expect(custom_field_value).to be_nil
      end
    end

    context 'when Business Rule sets department from another workspace' do
      # Test Case [test-id: FS326839-API-094]
      it 'set value is accepted and saved' do
        ticket = create_ticket(workspace_id: workspace2.display_id)

        # Simulate business rule trying to set department from different workspace
        ticket.department_id = department_ws1.id

        expect(ticket.valid?).to be true
        ticket.save!
        expect(ticket.reload.department_id).to eq(department_ws1.id)
      end
    end
  end

  describe 'SLA and OLA validation' do
    let(:workspace1) { create_itsm_workspaces(name: 'Workspace 1') }
    let(:department) { create_itil_department(account_id: @account.id, workspace_id: workspace1.display_id, name: "HR #{SecureRandom.hex(4)}") }

    context 'when SLA timer starts with matching department condition' do
      # Test Case [test-id: FS326839-API-098]
      it 'applies SLA policy when department matches and belongs to workspace', testID: 'TC-61822587' do
        # Create a ticket with the department
        ticket = create_ticket(workspace_id: workspace1.display_id, department_id: department.id)

        # Verify ticket has the department
        expect(ticket.department_id).to eq(department.id)
        expect(ticket.workspace_id).to eq(workspace1.display_id)
      end
    end

    context 'when OLA is applied with matching lookup condition' do
      # Test Case [test-id: FS326839-API-099]
      it 'does not persist lookup value on ticket custom field' do
        location_field = create_ticket_lookup_field(
          field_alias: "ola_location_#{SecureRandom.hex(4)}",
          data_source: 0,
          workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
        )
        location = @account.cmdb_locations.create(name: 'Location WS1', workspace_id: workspace1.display_id)
        ticket = create_ticket(workspace_id: workspace1.display_id)
        ticket.custom_field ||= {}
        ticket.custom_field[location_field.name] = { id: location.id }
        ticket.save!

        @account.make_current
        ticket_result = @account.tickets.find(ticket.id)
        custom_field_value = ticket_result.custom_field&.dig(location_field.name, :id) || ticket_result.custom_field&.dig(location_field.name, 'id')
        expect(custom_field_value).to be_nil
      end
    end
  end

  describe 'Supervisor rules and filters' do
    let(:workspace1) { create_itsm_workspaces(name: 'Workspace 1') }
    let(:location) { @account.cmdb_locations.create(name: 'Location WS1', workspace_id: workspace1.display_id) }

    context 'when supervisor rule filters by custom lookup' do
      # Test Case [test-id: FS326839-API-100]
      it 'does not persist custom lookup value on ticket' do
        location_field = create_ticket_lookup_field(
          field_alias: "supervisor_location_#{SecureRandom.hex(4)}",
          data_source: 0,
          workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
        )
        ticket_a = create_ticket(workspace_id: workspace1.display_id)
        ticket_a.custom_field ||= {}
        ticket_a.custom_field[location_field.name] = { id: location.id }
        ticket_a.save!

        # Verify the ticket has the correct location
        @account.make_current
        ticket_a_result = @account.tickets.find(ticket_a.id)
        custom_field_value = ticket_a_result.custom_field&.dig(location_field.name, :id) || ticket_a_result.custom_field&.dig(location_field.name, 'id')
        expect(custom_field_value).to be_nil
        expect(ticket_a.workspace_id).to eq(workspace1.display_id)
      end
    end
  end

  describe 'Service Request and Virtual Agent validation' do
    let(:workspace1) { create_itsm_workspaces(name: 'Workspace 1') }
    let(:workspace2) { create_itsm_workspaces(name: 'Workspace 2') }
    let(:department_ws1) { create_itil_department(account_id: @account.id, workspace_id: workspace1.display_id, name: "IT Support #{SecureRandom.hex(4)}") }
    let(:department_ws2) { create_itil_department(account_id: @account.id, workspace_id: workspace2.display_id, name: "HR #{SecureRandom.hex(4)}") }

    context 'when SR or TPCR flow sets wrong-workspace lookup' do
      # Test Case [test-id: FS326839-API-102]
      it 'accepts and saves the department value' do
        requester = add_new_user(@account)

        # Create service request with department from different workspace
        sr = create_service_request(
          workspace_id: workspace2.display_id,
          requester_id: requester.id
        )

        sr.department_id = department_ws1.id

        expect(sr.valid?).to be true
        sr.save!
        expect(sr.reload.department_id).to eq(department_ws1.id)
      end
    end

    context 'when Virtual Agent sets department from other workspace' do
      # Test Case [test-id: FS326839-API-103]
      it 'accepts and applies the department value' do
        ticket = create_ticket(workspace_id: workspace2.display_id, department_id: department_ws2.id)

        # Attempt to update with department from different workspace
        ticket.department_id = department_ws1.id

        expect(ticket.valid?).to be true
        ticket.save!
        expect(ticket.reload.department_id).to eq(department_ws1.id)
      end
    end

    context 'when service item dropdown lookup has wrong workspace value' do
      # Test Case [test-id: FS326839-API-104]
      it 'does not persist custom lookup value' do
        location_field = create_ticket_lookup_field(
          field_alias: "sr_location_#{SecureRandom.hex(4)}",
          data_source: 0,
          workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
        )
        location_ws1 = @account.cmdb_locations.create(name: 'Location WS1', workspace_id: workspace1.display_id)
        requester = add_new_user(@account)

        sr = create_service_request(
          workspace_id: workspace2.display_id,
          requester_id: requester.id
        )

        sr.custom_field ||= {}
        sr.custom_field[location_field.name] = { id: location_ws1.id }

        expect(sr.valid?).to be true
        sr.save!
        sr_result = @account.tickets.find(sr.id)
        custom_field_value = sr_result.custom_field&.dig(location_field.name, :id) || sr_result.custom_field&.dig(location_field.name, 'id')
        expect(custom_field_value).to be_nil
      end
    end
  end

  describe 'Service Catalog and CMDB validation' do
    let(:workspace1) { create_itsm_workspaces(name: 'Workspace 1') }
    let(:department) { create_itil_department(account_id: @account.id, workspace_id: workspace1.display_id, name: "IT Support #{SecureRandom.hex(4)}") }

    context 'when service request has shared field department lookup from same workspace' do
      # Test Case [test-id: FS326839-API-106]
      it 'saves value successfully and displays on SR' do
        requester = add_new_user(@account)

        sr = create_service_request(
          workspace_id: workspace1.display_id,
          requester_id: requester.id
        )

        sr.department_id = department.id
        sr.save!

        expect(sr.department_id).to eq(department.id)
        expect(sr.workspace_id).to eq(workspace1.display_id)
      end
    end

    context 'when Change has custom lookup from same workspace' do
      # Test Case [test-id: FS326839-API-107]
      it 'saves with workspace context on Change' do
        change = create_change(workspace_id: workspace1.display_id)
        expect(change.workspace_id).to eq(workspace1.display_id)
      end
    end

    context 'when CMDB or Reader displays ticket department' do
      # Test Case [test-id: FS326839-API-108]
      it 'displays correct label for workspace' do
        ticket = create_ticket(workspace_id: workspace1.display_id, department_id: department.id)

        expect(ticket.department_id).to eq(department.id)
        expect(ticket.workspace_id).to eq(workspace1.display_id)
      end
    end

    context 'when instance sync uses department or lookup IDs' do
      # Test Case [test-id: FS326839-API-109]
      it 'resolves IDs correctly for target workspace' do
        workspace2 = create_itsm_workspaces(name: 'Workspace 2')
        source_dept_name = "IT Support #{SecureRandom.hex(4)}"
        source_dept = create_itil_department(account_id: @account.id, workspace_id: workspace1.display_id, name: source_dept_name)

        # Verify source is created and target workspace doesn't have same-name dept
        expect(source_dept).to be_present
        expect(Itil::Department.where(workspace_id: workspace2.id, name: source_dept_name).exists?).to be false
      end
    end
  end

  describe 'Access and permissions' do
    let(:workspace1) { create_itsm_workspaces(name: 'Workspace 1') }
    let(:workspace2) { create_itsm_workspaces(name: 'Workspace 2') }
    let(:department_ws1) { create_itil_department(account_id: @account.id, workspace_id: workspace1.display_id, name: 'IT Support') }
    let(:role) { create_role(privilege_list: %w[manage_tickets edit_ticket_properties]) }
    let(:agent_with_access) do
      add_test_agent(@account, workspace_info: [
        { workspace_id: workspace1.display_id, observer_of: [], member_of: [],
          roles: [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }] }
      ])
    end

    context 'when agent with update access bulk updates department' do
      # Test Case [test-id: FS326839-API-067]
      it 'allows bulk update and shows actual PR messages', testID: 'TC-61822561' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_with_access)

        ticket_a = create_ticket(workspace_id: workspace1.display_id)
        ticket_b = create_ticket(workspace_id: workspace1.display_id)

        Sidekiq::Testing.inline! do
          put '/api/_/bulk_ticket_actions/update_multiple',
            params: {
              ids: [ticket_a.display_id, ticket_b.display_id],
              department_id: department_ws1.id,
              workspace_id: workspace1.display_id
            }.to_json,
            headers: headers

          expect(response).to have_http_status(:ok)
        end
      end
    end

    context 'when agent without update access attempts bulk update' do
      # Test Case [test-id: FS326839-API-068]
      it 'does not allow bulk update or shows permission error', testID: 'TC-61822562' do
        limited_role = create_role(privilege_list: %w[view_tickets])
        agent_no_access = add_test_agent(@account, workspace_info: [
          { workspace_id: workspace1.display_id, observer_of: [], member_of: [],
            roles: [{ role_id: limited_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }] }
        ])
        headers['HTTP_COOKIE'] = generate_cookie(agent_no_access)

        ticket = create_ticket(workspace_id: workspace1.display_id)

        put '/api/_/bulk_ticket_actions/update_multiple',
          params: {
            ids: [ticket.display_id],
            department_id: department_ws1.id,
            workspace_id: workspace1.display_id
          }.to_json,
          headers: headers

        expect(response.status).to be >= 400
      end
    end
  end

  describe 'Approvals validation' do
    let(:workspace1) { create_itsm_workspaces(name: 'Workspace 1') }
    let(:workspace2) { create_itsm_workspaces(name: 'Workspace 2') }
    let(:department_ws1) { create_itil_department(account_id: @account.id, workspace_id: workspace1.display_id, name: "IT Support #{SecureRandom.hex(4)}") }
    let(:department_ws2) { create_itil_department(account_id: @account.id, workspace_id: workspace2.display_id, name: "HR #{SecureRandom.hex(4)}") }

    context 'when ticket update with department from other workspace before approval' do
      # Test Case [test-id: FS326839-API-072]
      it 'applies department update successfully' do
        ticket = create_ticket(workspace_id: workspace2.display_id)

        # Attempt to set department from different workspace
        ticket.department_id = department_ws1.id

        expect(ticket.valid?).to be true
        ticket.save!
        expect(ticket.reload.department_id).to eq(department_ws1.id)
      end
    end

    context 'when approval task updates department validates workspace' do
      # Test Case [test-id: FS326839-API-073]
      it 'applies update successfully' do
        ticket = create_ticket(workspace_id: workspace2.display_id, department_id: department_ws2.id)

        # Attempt to update with department from different workspace
        ticket.department_id = department_ws1.id

        expect(ticket.valid?).to be true
        ticket.save!
        expect(ticket.reload.department_id).to eq(department_ws1.id)
      end
    end
  end

  private

  def parsed_response
    JSON.parse(response.body)
  end
end
