# frozen_string_literal: true

# Integration tests for FS-326839: Custom lookup field validation
# Test Case Coverage: Location, Contact, Department, Agents, All users lookups

require 'integration_spec_helper'

RSpec.describe 'Custom Lookup Validation - Client and Workspace Scoping', type: :request, msp: true do
  include FactoryBot::Syntax::Methods
  include Integration::BaseApiHelper
  include Integration::Core::TicketApiHelper
  include ClientHelper
  include WorkspacesHelper
  include Itil::ItilModuleHelper
  include TicketHelper
  include UsersHelper

  let(:headers) { {} }
  let(:admin_user) { @account.account_managers.first }
  let(:api_headers) do
    {
      'Authorization' => generate_authorization_header(admin_user),
      'Content-Type' => 'application/json'
    }
  end

  before do
    # Ensure workspace form exists for client creation
    if @account.workspace_form.blank?
      workspace_form = @account.build_workspace_form(
        name: 'Workspace Form',
        fields: FormService::ClientFields.get_default_fields
      )
      workspace_form.save!
    end

    headers['HTTP_COOKIE'] = generate_cookie(admin_user)
    headers['Content-Type'] = 'application/json'
  end

  describe 'Custom lookup - Location', account_mode: :msp do
    context 'when bulk updating with location from same client' do
      # Test Case [test-id: FS326839-API-022]
      it 'shows success toaster and updates all tickets', testID: 'TC-61822524' do
        # Create custom location field
        location_field = create_ticket_lookup_field(
          field_alias: 'custom_location_022',
          data_source: 0,  # 0 = locations
          workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
        )

        client_a = create_client(@account, name: 'Client A')

        # Create location for client A
        location_a = Cmdb::Location.create!(
          account_id: @account.id,
          name: 'Location A',
          workspace_id: client_a.display_id
        )

        contact_a = add_new_user(@account, workspace_id: client_a.display_id)
        ticket1 = create_ticket(workspace_id: client_a.display_id, requester_id: contact_a.id)
        ticket2 = create_ticket(workspace_id: client_a.display_id, requester_id: contact_a.id)

        Sidekiq::Testing.inline! do
          put '/api/_/bulk_ticket_actions/update_multiple',
            params: {
              ids: [ticket1.display_id, ticket2.display_id],
              custom_fields: {
                location_field.api_name => location_a.id
              }
            },
            headers: headers,
            as: :json

          expect(response).to have_http_status(:ok), "Bulk update failed: #{response.status} - #{response.body}"
        end

        # Verify tickets updated
        ticket1.reload
        ticket2.reload
        @account.make_current
        ticket1_result = @account.tickets.find(ticket1.id)
        ticket2_result = @account.tickets.find(ticket2.id)
        expect(ticket1_result.custom_field[location_field.name][:id]).to eq(location_a.id)
        expect(ticket2_result.custom_field[location_field.name][:id]).to eq(location_a.id)
      end
    end

    context 'when bulk updating with location from different client' do
      # Test Case [test-id: FS326839-API-023]
      it 'shows toaster with custom field label in impacted fields', testID: 'TC-61822525' do
        # Create custom location field
        location_field = create_ticket_lookup_field(
          field_alias: 'custom_location_023',
          data_source: 0,  # 0 = locations
          workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
        )

        client_a = create_client(@account, name: 'Client A')
        client_b = create_client(@account, name: 'Client B')

        # Create location for client A
        location_a = Cmdb::Location.create!(
          account_id: @account.id,
          name: 'Location A',
          workspace_id: client_a.display_id
        )

        contact_a = add_new_user(@account, workspace_id: client_a.display_id)
        contact_b = add_new_user(@account, workspace_id: client_b.display_id)
        ticket_a = create_ticket(workspace_id: client_a.display_id, requester_id: contact_a.id)
        ticket_b = create_ticket(workspace_id: client_b.display_id, requester_id: contact_b.id)

        Sidekiq::Testing.inline! do
          put '/api/_/bulk_ticket_actions/update_multiple',
            params: {
              ids: [ticket_a.display_id, ticket_b.display_id],
              custom_fields: {
                location_field.api_name => location_a.id
              }
            },
            headers: headers,
            as: :json

          expect(response).to have_http_status(:multi_status)
          response_body = JSON.parse(response.body)

          # Check for partial success
          expect(response_body['success_count']).to be > 0
          expect(response_body['failed_count']).to be > 0

          errors = response_body['errors']
          expect(errors).to be_an(Array)
          expect(errors.first['code']).to eq('violated_custom_field_client')
          expect(errors.first['ids']).to include(ticket_b.display_id)
        end

        # Verify only ticket A was updated
        ticket_a.reload
        @account.make_current
        ticket_a_result = @account.tickets.find(ticket_a.id)
        expect(ticket_a_result.custom_field[location_field.name][:id]).to eq(location_a.id)
      end
    end

    context 'when location lookup is global (workspace-level)' do
      # Test Case [test-id: FS326839-API-024]
      it 'validates client scoping even with global lookup field' do
        # Create custom location field (global field, but values are still client-scoped in MSP)
        location_field = create_ticket_lookup_field(
          field_alias: 'custom_location_024',
          data_source: 0,  # 0 = locations
          workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
        )

        client_a = create_client(@account, name: 'Client A')
        client_b = create_client(@account, name: 'Client B')

        # Create location for client A
        location_a = Cmdb::Location.create!(
          account_id: @account.id,
          name: 'Location A',
          workspace_id: client_a.display_id
        )

        contact_a = add_new_user(@account, workspace_id: client_a.display_id)
        contact_b = add_new_user(@account, workspace_id: client_b.display_id)
        ticket_a = create_ticket(workspace_id: client_a.display_id, requester_id: contact_a.id)
        ticket_b = create_ticket(workspace_id: client_b.display_id, requester_id: contact_b.id)

        Sidekiq::Testing.inline! do
          put '/api/_/bulk_ticket_actions/update_multiple',
            params: {
              ids: [ticket_a.display_id, ticket_b.display_id],
              custom_fields: {
                location_field.api_name => location_a.id
              }
            },
            headers: headers,
            as: :json

          expect(response).to have_http_status(:multi_status)
          response_body = JSON.parse(response.body)

          # Check for partial success
          expect(response_body['success_count']).to be > 0
          expect(response_body['failed_count']).to be > 0

          errors = response_body['errors']
          expect(errors).to be_an(Array)
          expect(errors.first['ids']).to include(ticket_b.display_id)
        end

        # Verify only ticket A was updated
        ticket_a.reload
        @account.make_current
        ticket_a_result = @account.tickets.find(ticket_a.id)
        expect(ticket_a_result.custom_field[location_field.name][:id]).to eq(location_a.id)
      end
    end

    context 'when updating via Public API with location from other client' do
      # Test Case [test-id: FS326839-API-026]
      it 'returns 400 with validation error', testID: %w[TC-61822528 TC-61822576] do
        # Create custom location field
        location_field = create_ticket_lookup_field(
          field_alias: 'custom_location_026',
          data_source: 0,  # 0 = locations
          workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
        )

        client_a = create_client(@account, name: 'Client A')
        client_b = create_client(@account, name: 'Client B')

        # Create locations for both clients
        location_b = Cmdb::Location.create!(
          account_id: @account.id,
          name: 'Location B',
          workspace_id: client_b.display_id
        )

        contact_a = add_new_user(@account, workspace_id: client_a.display_id)
        ticket = create_ticket(workspace_id: client_a.display_id, requester_id: contact_a.id)

        # Using Public API authentication
        auth_headers = {
          'Authorization' => generate_authorization_header(admin_user),
          'Content-Type' => 'application/json',
          'Accept' => 'application/json'
        }

        patch "/api/v2/tickets/#{ticket.display_id}",
          params: {
            ticket: {
              custom_fields: {
                location_field.api_name => location_b.id
              }
            }
          },
          headers: auth_headers,
          as: :json

        expect(response).to have_http_status(:bad_request)
        json_body = JSON.parse(response.body)
        expect(json_body['description'] || json_body['errors']).to be_present
      end
    end
  end

  describe 'Custom lookup - Contact/Requester', account_mode: :msp do
    context 'when bulk updating with contact from same client' do
      # Test Case [test-id: FS326839-API-028]
      it 'shows success toaster and updates all tickets', testID: 'TC-61822529' do
        # Create custom contact field
        contact_field = create_ticket_lookup_field(
          field_alias: 'custom_contact_028',
          data_source: 1,  # 1 = requesters/contacts
          workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
        )

        client_a = create_client(@account, name: 'Client A')

        # Create contact for client A
        contact_a = add_new_user(@account, workspace_id: client_a.display_id)

        ticket1 = create_ticket(workspace_id: client_a.display_id, requester_id: contact_a.id)
        ticket2 = create_ticket(workspace_id: client_a.display_id, requester_id: contact_a.id)

        Sidekiq::Testing.inline! do
          put '/api/_/bulk_ticket_actions/update_multiple',
            params: {
              ids: [ticket1.display_id, ticket2.display_id],
              custom_fields: {
                contact_field.api_name => contact_a.id
              }
            },
            headers: headers,
            as: :json

          expect(response).to have_http_status(:ok), "Bulk update failed: #{response.status} - #{response.body}"
        end

        # Verify tickets updated
        ticket1.reload
        ticket2.reload
        @account.make_current
        ticket1_result = @account.tickets.find(ticket1.id)
        ticket2_result = @account.tickets.find(ticket2.id)
        expect(ticket1_result.custom_field[contact_field.name][:id]).to eq(contact_a.id)
        expect(ticket2_result.custom_field[contact_field.name][:id]).to eq(contact_a.id)
      end
    end

    context 'when bulk updating with contact from different client' do
      # Test Case [test-id: FS326839-API-029]
      it 'shows toaster with custom field label in impacted fields', testID: 'TC-61822530' do
        # Create custom contact field
        contact_field = create_ticket_lookup_field(
          field_alias: 'custom_contact_029',
          data_source: 1,  # 1 = requesters/contacts
          workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
        )

        client_a = create_client(@account, name: 'Client A')
        client_b = create_client(@account, name: 'Client B')

        # Create contact for client A
        contact_a = add_new_user(@account, workspace_id: client_a.display_id)
        contact_b = add_new_user(@account, workspace_id: client_b.display_id)

        ticket_a = create_ticket(workspace_id: client_a.display_id, requester_id: contact_a.id)
        ticket_b = create_ticket(workspace_id: client_b.display_id, requester_id: contact_b.id)

        Sidekiq::Testing.inline! do
          put '/api/_/bulk_ticket_actions/update_multiple',
            params: {
              ids: [ticket_a.display_id, ticket_b.display_id],
              custom_fields: {
                contact_field.api_name => contact_a.id
              }
            },
            headers: headers,
            as: :json

          expect(response).to have_http_status(:multi_status)
          response_body = JSON.parse(response.body)

          # Check for partial success
          expect(response_body['success_count']).to be > 0
          expect(response_body['failed_count']).to be > 0

          errors = response_body['errors']
          expect(errors).to be_an(Array)
          expect(errors.first['code']).to eq('violated_custom_field_client')
          expect(errors.first['ids']).to include(ticket_b.display_id)
        end

        # Verify only ticket A was updated
        ticket_a.reload
        @account.make_current
        ticket_a_result = @account.tickets.find(ticket_a.id)
        expect(ticket_a_result.custom_field[contact_field.name][:id]).to eq(contact_a.id)
      end
    end

    context 'when contact lookup is global' do
      # Test Case [test-id: FS326839-API-030]
      it 'validates client scoping even with global lookup field', testID: 'TC-61822530' do
        # Create custom contact field (global field, but values are still client-scoped in MSP)
        contact_field = create_ticket_lookup_field(
          field_alias: 'custom_contact_030',
          data_source: 1,  # 1 = requesters/contacts
          workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
        )

        client_a = create_client(@account, name: 'Client A')
        client_b = create_client(@account, name: 'Client B')

        # Create contact for client A
        contact_a = add_new_user(@account, workspace_id: client_a.display_id)
        contact_b = add_new_user(@account, workspace_id: client_b.display_id)

        ticket_a = create_ticket(workspace_id: client_a.display_id, requester_id: contact_a.id)
        ticket_b = create_ticket(workspace_id: client_b.display_id, requester_id: contact_b.id)

        Sidekiq::Testing.inline! do
          put '/api/_/bulk_ticket_actions/update_multiple',
            params: {
              ids: [ticket_a.display_id, ticket_b.display_id],
              custom_fields: {
                contact_field.api_name => contact_a.id
              }
            },
            headers: headers,
            as: :json

          expect(response).to have_http_status(:multi_status)
          response_body = JSON.parse(response.body)

          # Check for partial success
          expect(response_body['success_count']).to be > 0
          expect(response_body['failed_count']).to be > 0

          errors = response_body['errors']
          expect(errors).to be_an(Array)
          expect(errors.first['ids']).to include(ticket_b.display_id)
        end

        # Verify only ticket A was updated
        ticket_a.reload
        @account.make_current
        ticket_a_result = @account.tickets.find(ticket_a.id)
        expect(ticket_a_result.custom_field[contact_field.name][:id]).to eq(contact_a.id)
      end
    end
  end

  describe 'Custom lookup - Department', account_mode: :msp do
    context 'when bulk updating custom department lookup with same client' do
      # Test Case [test-id: FS326839-API-035]
      it 'updates all tickets successfully', testID: 'TC-61822535' do
        # Create custom department field
        dept_field = create_ticket_lookup_field(
          field_alias: 'custom_department_035',
          data_source: 5,  # 5 = departments
          workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
        )

        client_a = create_client(@account, name: 'Client A')

        department_a = create_itil_department(
          account_id: @account.id,
          name: 'Department A',
          workspace_id: client_a.display_id
        )

        contact_a = add_new_user(@account, workspace_id: client_a.display_id)
        ticket1 = create_ticket(workspace_id: client_a.display_id, requester_id: contact_a.id)
        ticket2 = create_ticket(workspace_id: client_a.display_id, requester_id: contact_a.id)

        Sidekiq::Testing.inline! do
          put '/api/_/bulk_ticket_actions/update_multiple',
            params: {
              ids: [ticket1.display_id, ticket2.display_id],
              custom_fields: {
                dept_field.api_name => department_a.id
              }
            },
            headers: headers,
            as: :json

          expect(response).to have_http_status(:ok), "Bulk update failed: #{response.status} - #{response.body}"
        end

        # Verify tickets updated
        ticket1.reload
        ticket2.reload
        @account.make_current
        ticket1_result = @account.tickets.find(ticket1.id)
        ticket2_result = @account.tickets.find(ticket2.id)
        expect(ticket1_result.custom_field[dept_field.name][:id]).to eq(department_a.id)
        expect(ticket2_result.custom_field[dept_field.name][:id]).to eq(department_a.id)
      end
    end

    context 'when bulk updating custom department lookup with different client' do
      # Test Case [test-id: FS326839-API-036]
      it 'only updates matching client tickets and shows field label in error', testID: 'TC-61822536' do
        # Create custom department field
        dept_field = create_ticket_lookup_field(
          field_alias: 'custom_department_036',
          data_source: 5,  # 5 = departments
          workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
        )

        client_a = create_client(@account, name: 'Client A')
        client_b = create_client(@account, name: 'Client B')

        department_a = create_itil_department(
          account_id: @account.id,
          name: 'Department A',
          workspace_id: client_a.display_id
        )

        contact_a = add_new_user(@account, workspace_id: client_a.display_id)
        contact_b = add_new_user(@account, workspace_id: client_b.display_id)
        ticket_a = create_ticket(workspace_id: client_a.display_id, requester_id: contact_a.id)
        ticket_b = create_ticket(workspace_id: client_b.display_id, requester_id: contact_b.id)

        Sidekiq::Testing.inline! do
          put '/api/_/bulk_ticket_actions/update_multiple',
            params: {
              ids: [ticket_a.display_id, ticket_b.display_id],
              custom_fields: {
                dept_field.api_name => department_a.id
              }
            },
            headers: headers,
            as: :json

          expect(response).to have_http_status(:multi_status)
          response_body = JSON.parse(response.body)

          # Check for partial success
          expect(response_body['success_count']).to be > 0
          expect(response_body['failed_count']).to be > 0

          errors = response_body['errors']
          expect(errors).to be_an(Array)
          expect(errors.first['ids']).to include(ticket_b.display_id)
        end

        # Verify only ticket A was updated
        ticket_a.reload
        @account.make_current
        ticket_a_result = @account.tickets.find(ticket_a.id)
        expect(ticket_a_result.custom_field[dept_field.name][:id]).to eq(department_a.id)
      end
    end
  end

  describe 'Custom lookup - Agents (workspace-scoped)', account_mode: :msp do
    context 'when bulk updating with agent from same workspace' do
      # Test Case [test-id: FS326839-API-043]
      it 'updates all tickets in that workspace successfully', testID: 'TC-61822542' do
        # Create custom agent field
        agent_field = create_ticket_lookup_field(
          field_alias: 'custom_agent_043',
          data_source: 2,  # 2 = agents (not client-scoped in MSP)
          workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
        )

        client_a = create_client(@account, name: 'Client A')
        client_b = create_client(@account, name: 'Client B')

        # Get an agent from the account
        agent = @account.account_managers.first

        contact_a = add_new_user(@account, workspace_id: client_a.display_id)
        contact_b = add_new_user(@account, workspace_id: client_b.display_id)
        ticket_a = create_ticket(workspace_id: client_a.display_id, requester_id: contact_a.id)
        ticket_b = create_ticket(workspace_id: client_b.display_id, requester_id: contact_b.id)

        Sidekiq::Testing.inline! do
          put '/api/_/bulk_ticket_actions/update_multiple',
            params: {
              ids: [ticket_a.display_id, ticket_b.display_id],
              custom_fields: {
                agent_field.api_name => agent.id
              }
            },
            headers: headers,
            as: :json

          expect(response).to have_http_status(:ok), "Bulk update failed: #{response.status} - #{response.body}"
        end

        # Verify both tickets updated (agents are workspace-scoped, not client-scoped)
        ticket_a.reload
        ticket_b.reload
        @account.make_current
        ticket_a_result = @account.tickets.find(ticket_a.id)
        ticket_b_result = @account.tickets.find(ticket_b.id)
        expect(ticket_a_result.custom_field[agent_field.name][:id]).to eq(agent.id)
        expect(ticket_b_result.custom_field[agent_field.name][:id]).to eq(agent.id)
      end
    end
  end

  describe 'Custom lookup - All users (global field)', account_mode: :msp do
    context 'when bulk updating with user from Client A' do
      # Test Case [test-id: FS326839-API-044]
      it 'validates client scoping when updating with global field', testID: 'TC-61822543' do
        # Create custom all users field (GLOBAL field - bulk operations only work with global fields)
        all_users_field = create_ticket_lookup_field(
          field_alias: 'custom_all_users_044',
          data_source: 4,  # 4 = all users
          workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
        )

        client_a = create_client(@account, name: 'Client A')
        client_b = create_client(@account, name: 'Client B')

        # Create user for client A
        user_client_a = add_new_user(@account, workspace_id: client_a.display_id)

        contact_a = add_new_user(@account, workspace_id: client_a.display_id)
        contact_b = add_new_user(@account, workspace_id: client_b.display_id)
        ticket_a = create_ticket(workspace_id: client_a.display_id, requester_id: contact_a.id)
        ticket_b = create_ticket(workspace_id: client_b.display_id, requester_id: contact_b.id)

        Sidekiq::Testing.inline! do
          put '/api/_/bulk_ticket_actions/update_multiple',
            params: {
              ids: [ticket_a.display_id, ticket_b.display_id],
              custom_fields: {
                all_users_field.api_name => user_client_a.id
              }
            },
            headers: headers,
            as: :json

          # Global field is visible in bulk operations
          # But client scoping should still apply: user_client_a belongs to client A
          # So only ticket_a should be updated successfully, ticket_b should fail
          expect(response).to have_http_status(:multi_status)
          response_body = JSON.parse(response.body)

          expect(response_body['success_count']).to eq(1)
          expect(response_body['failed_count']).to eq(1)

          errors = response_body['errors']
          expect(errors).to be_an(Array)
          expect(errors.first['ids']).to include(ticket_b.display_id)
        end

        # Verify only ticket A was updated with the user
        ticket_a.reload
        ticket_b.reload
        @account.make_current
        ticket_a_result = @account.tickets.find(ticket_a.id)
        ticket_b_result = @account.tickets.find(ticket_b.id)
        expect(ticket_a_result.custom_field[all_users_field.name][:id]).to eq(user_client_a.id)
        expect(ticket_b_result.custom_field[all_users_field.name]).to be_nil
      end
    end

    context 'when bulk updating with global agent' do
      # Test Case [test-id: FS326839-API-045]
      it 'accepts agent for tickets from any client since agents are global', testID: %w[TC-61822531 TC-61822556] do
        # Create custom all users field (GLOBAL field - bulk operations only work with global fields)
        all_users_field = create_ticket_lookup_field(
          field_alias: 'custom_all_users_045',
          data_source: 4,  # 4 = all users
          workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
        )

        client_a = create_client(@account, name: 'Client A')
        client_b = create_client(@account, name: 'Client B')

        # Get a global agent
        agent = @account.account_managers.first

        contact_a = add_new_user(@account, workspace_id: client_a.display_id)
        contact_b = add_new_user(@account, workspace_id: client_b.display_id)
        ticket_a = create_ticket(workspace_id: client_a.display_id, requester_id: contact_a.id)
        ticket_b = create_ticket(workspace_id: client_b.display_id, requester_id: contact_b.id)

        Sidekiq::Testing.inline! do
          put '/api/_/bulk_ticket_actions/update_multiple',
            params: {
              ids: [ticket_a.display_id, ticket_b.display_id],
              custom_fields: {
                all_users_field.api_name => agent.id
              }
            },
            headers: headers,
            as: :json

          # Since agents are global in MSP, they should be accepted for tickets from any client
          # Both tickets should be updated successfully
          expect(response).to have_http_status(:ok), "Bulk update failed: #{response.status} - #{response.body}"
        end

        # Verify both tickets were updated with the agent
        ticket_a.reload
        ticket_b.reload
        @account.make_current
        ticket_a_result = @account.tickets.find(ticket_a.id)
        ticket_b_result = @account.tickets.find(ticket_b.id)
        expect(ticket_a_result.custom_field[all_users_field.name][:id]).to eq(agent.id)
        expect(ticket_b_result.custom_field[all_users_field.name][:id]).to eq(agent.id)
      end
    end
  end

  describe 'Global vs Local custom fields', account_mode: :msp do
    context 'when global custom lookup is bulk updated' do
      # Test Case [test-id: FS326839-API-060]
      it 'validates client scoping even with global field' do
        # Create custom location field (global field, but values are still client-scoped in MSP)
        global_lookup = create_ticket_lookup_field(
          field_alias: 'global_location_060',
          data_source: 0,  # 0 = locations
          workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
        )

        client_a = create_client(@account, name: 'Client A')
        client_b = create_client(@account, name: 'Client B')

        # Create location for client A
        location_a = Cmdb::Location.create!(
          account_id: @account.id,
          name: 'Location A',
          workspace_id: client_a.display_id
        )

        contact_a = add_new_user(@account, workspace_id: client_a.display_id)
        contact_b = add_new_user(@account, workspace_id: client_b.display_id)
        ticket_a = create_ticket(workspace_id: client_a.display_id, requester_id: contact_a.id)
        ticket_b = create_ticket(workspace_id: client_b.display_id, requester_id: contact_b.id)

        Sidekiq::Testing.inline! do
          put '/api/_/bulk_ticket_actions/update_multiple',
            params: {
              ids: [ticket_a.display_id, ticket_b.display_id],
              custom_fields: {
                global_lookup.api_name => location_a.id
              }
            },
            headers: headers,
            as: :json

          expect(response).to have_http_status(:multi_status)
          response_body = JSON.parse(response.body)

          # Check for partial success
          expect(response_body['success_count']).to be > 0
          expect(response_body['failed_count']).to be > 0

          errors = response_body['errors']
          expect(errors).to be_an(Array)
          expect(errors.first['ids']).to include(ticket_b.display_id)
        end

        # Verify only ticket A was updated
        ticket_a.reload
        @account.make_current
        ticket_a_result = @account.tickets.find(ticket_a.id)
        expect(ticket_a_result.custom_field[global_lookup.name][:id]).to eq(location_a.id)
      end
    end
  end

  describe 'Lookup API validation', account_mode: :msp do
    # Test Case [test-id: FS326839-API-092]
    it 'returns workspace-valid options for department lookup autocomplete', testID: 'TC-61822582' do
      client_a = create_client(@account, name: 'Client A')
      client_b = create_client(@account, name: 'Client B')

      create_itil_department(
        account_id: @account.id,
        name: 'Department Alpha',
        workspace_id: client_a.display_id
      )
      create_itil_department(
        account_id: @account.id,
        name: 'Department Beta',
        workspace_id: client_b.display_id
      )

      get '/api/_/search/autocomplete/departments',
        params: { query: 'Department' },
        headers: headers,
        as: :json

      expect(response).to have_http_status(:ok)

      json_body = JSON.parse(response.body)
      departments = json_body['departments'] || json_body['results'] || json_body
      expect(departments).to be_an(Array)
      expect(departments.count).to be >= 2
    end
  end

  private

  def json_response
    JSON.parse(response.body)
  end
end
