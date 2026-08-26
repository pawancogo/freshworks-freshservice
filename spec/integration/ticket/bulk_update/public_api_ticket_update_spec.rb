# frozen_string_literal: true

# Integration tests for FS-326839: Public API ticket update with client-scoped fields
# Test Case Coverage: Public API single ticket update (department and custom lookups)

require 'integration_spec_helper'

RSpec.describe 'Public API Ticket Update - Client-scoped Validation', type: :request, msp: true do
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
  let(:auth_headers) do
    {
      'Authorization' => generate_authorization_header(admin_user),
      'Content-Type' => 'application/json',
      'Accept' => 'application/json'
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
  end

  describe 'PATCH /api/v2/tickets/:id - Department field', account_mode: :msp do
    context 'when updating with department from same client' do
      # Test Case [test-id: FS326839-API-084]
      it 'returns 200 and updates the ticket', testID: 'TC-61822575' do
        client_a = create_client(@account, name: 'Client A')
        department_a = create_itil_department(
          account_id: @account.id,
          name: 'Department A',
          workspace_id: client_a.display_id
        )
        contact_a = add_new_user(@account, workspace_id: client_a.display_id)
        ticket = create_ticket(workspace_id: client_a.display_id, requester_id: contact_a.id)

        patch "/api/v2/tickets/#{ticket.display_id}",
          params: { department_id: department_a.id },
          headers: auth_headers,
          as: :json

        expect(response).to have_http_status(:ok)

        ticket.reload
        expect(ticket.department_id).to eq(department_a.id)
      end
    end

    context 'when updating with department from another client' do
      # Test Case [test-id: FS326839-API-083]
      it 'returns 400 with error message that department is not associated with client', testID: 'TC-61822574' do
        client_a = create_client(@account, name: 'Client A')
        client_b = create_client(@account, name: 'Client B')
        department_b = create_itil_department(
          account_id: @account.id,
          name: 'Department B',
          workspace_id: client_b.display_id
        )
        contact_a = add_new_user(@account, workspace_id: client_a.display_id)
        ticket = create_ticket(workspace_id: client_a.display_id, requester_id: contact_a.id)

        patch "/api/v2/tickets/#{ticket.display_id}",
          params: { department_id: department_b.id },
          headers: auth_headers,
          as: :json

        expect(response).to have_http_status(:bad_request)
        json_body = JSON.parse(response.body)
        expect(json_body['description'] || json_body['errors']).to be_present
      end
    end
  end

  describe 'PATCH /api/v2/tickets/:id - Custom Location lookup', account_mode: :msp do
    context 'when updating with location from same client' do
      # Test Case [test-id: FS326839-API-086]
      it 'returns 200 and updates the ticket', testID: 'TC-61822577' do
        # Create custom location field for tickets
        location_field = create_ticket_lookup_field(
          field_alias: 'custom_location',
          data_source: 0,  # 0 = locations (DATA_SOURCES[0] = [1, :locations, ...])
          workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID  # Global field
        )

        client_a = create_client(@account, name: 'Client A')

        # Create location for client A
        location_a = Cmdb::Location.create!(
          account_id: @account.id,
          name: 'Location A',
          workspace_id: client_a.display_id
        )

        contact_a = add_new_user(@account, workspace_id: client_a.display_id)
        ticket = create_ticket(workspace_id: client_a.display_id, requester_id: contact_a.id)

        patch "/api/v2/tickets/#{ticket.display_id}",
          params: {
            ticket: {
              custom_fields: {
                location_field.api_name => location_a.id
              }
            }
          },
          headers: auth_headers,
          as: :json

        expect(response).to have_http_status(:ok)

        @account.make_current
        result_ticket = @account.tickets.find(ticket.id)
        expect(result_ticket.custom_field[location_field.name][:id]).to eq(location_a.id)
      end
    end

    context 'when updating with location from another client' do
      # Test Case [test-id: FS326839-API-085]
      it 'returns 400 with validation error', testID: %w[TC-61822528 TC-61822576] do
        # Create custom location field
        location_field = create_ticket_lookup_field(
          field_alias: 'custom_new_location',
          data_source: 0,  # 0 = locations (DATA_SOURCES[0] = [1, :locations, ...])
          workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
        )

        client_a = create_client(@account, name: 'Client A')
        client_b = create_client(@account, name: 'Client B')

        # Create location for client B
        location_b = Cmdb::Location.create!(
          account_id: @account.id,
          name: 'Location B',
          workspace_id: client_b.display_id
        )

        contact_a = add_new_user(@account, workspace_id: client_a.display_id)
        ticket = create_ticket(workspace_id: client_a.display_id, requester_id: contact_a.id)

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

  describe 'PATCH /api/v2/tickets/:id - Custom Contact/Requester lookup', account_mode: :msp do
    context 'when updating with contact from same client' do
      # Test Case [test-id: FS326839-API-088]
      it 'returns 200 and updates the ticket', testID: 'TC-61822579' do
        # Create custom contact field
        contact_field = create_ticket_lookup_field(
          field_alias: 'custom_contact4',
          data_source: 1,  # 1 = requesters/contacts (DATA_SOURCES[1] = [2, :requesters, ...])
          workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
        )

        client_a = create_client(@account, name: 'Client A')

        # Create contact for client A
        contact_a = add_new_user(@account, workspace_id: client_a.display_id)

        ticket = create_ticket(workspace_id: client_a.display_id, requester_id: contact_a.id)

        patch "/api/v2/tickets/#{ticket.display_id}",
          params: {
            ticket: {
              custom_fields: {
                contact_field.api_name => contact_a.id
              }
            }
          },
          headers: auth_headers,
          as: :json

        expect(response).to have_http_status(:ok)

        @account.make_current
        result_ticket = @account.tickets.find(ticket.id)
        expect(result_ticket.custom_field[contact_field.name][:id]).to eq(contact_a.id)
      end
    end

    context 'when updating with contact from another client' do
      # Test Case [test-id: FS326839-API-087]
      it 'returns 400 with validation error', testID: %w[TC-61822533 TC-61822578] do
        # Create custom contact field
        contact_field = create_ticket_lookup_field(
          field_alias: 'custom_contact2',
          data_source: 1,  # 1 = requesters/contacts (DATA_SOURCES[1] = [2, :requesters, ...])
          workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
        )

        client_a = create_client(@account, name: 'Client A')
        client_b = create_client(@account, name: 'Client B')

        # Create contact for client B
        contact_b = add_new_user(@account, workspace_id: client_b.display_id)
        contact_a = add_new_user(@account, workspace_id: client_a.display_id)
        ticket = create_ticket(workspace_id: client_a.display_id, requester_id: contact_a.id)

        patch "/api/v2/tickets/#{ticket.display_id}",
          params: {
            ticket: {
              custom_fields: {
                contact_field.api_name => contact_b.id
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

    context 'when updating with contact from inactive or deleted client' do
      # Test Case [test-id: FS326839-API-033]
      it 'returns 400 with validation error for inactive/deleted client', testID: 'TC-61822534' do
        # Create custom contact field
        contact_field = create_ticket_lookup_field(
          field_alias: 'custom_contact3',
          data_source: 1,  # 1 = requesters/contacts (DATA_SOURCES[1] = [2, :requesters, ...])
          workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
        )

        client_a = create_client(@account, name: 'Client A')
        inactive_client = create_client(@account, name: 'Inactive Client', active: false)

        # Create contact for inactive client
        contact_inactive = add_new_user(@account, workspace_id: inactive_client.display_id)
        contact_a = add_new_user(@account, workspace_id: client_a.display_id)
        ticket = create_ticket(workspace_id: client_a.display_id, requester_id: contact_a.id)

        patch "/api/v2/tickets/#{ticket.display_id}",
          params: {
            ticket: {
              custom_fields: {
                contact_field.api_name => contact_inactive.id
              }
            }
          },
          headers: auth_headers,
          as: :json

        expect(response).to have_http_status(:bad_request)
        json_body = JSON.parse(response.body)
        expect(json_body['description'] || json_body['errors']).to eq('Validation failed')
      end
    end
  end

  describe 'PATCH /api/v2/tickets/:id - Custom Department lookup', account_mode: :msp do
    context 'when updating with custom department lookup from same client' do
      # Test Case [test-id: FS326839-API-090]
      it 'returns 200 and updates the ticket', testID: 'TC-61822581' do
        # Create custom department field
        dept_field = create_ticket_lookup_field(
          field_alias: 'custom_department3',
          data_source: 5,  # 5 = departments (DATA_SOURCES[5] = [6, :departments, ...])
          workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
        )

        client_a = create_client(@account, name: 'Client A')

        department_a = create_itil_department(
          account_id: @account.id,
          name: 'Department A',
          workspace_id: client_a.display_id
        )

        contact_a = add_new_user(@account, workspace_id: client_a.display_id)
        ticket = create_ticket(workspace_id: client_a.display_id, requester_id: contact_a.id)

        patch "/api/v2/tickets/#{ticket.display_id}",
          params: {
            ticket: {
              custom_fields: {
                dept_field.api_name => department_a.id
              }
            }
          },
          headers: auth_headers,
          as: :json

        expect(response).to have_http_status(:ok)

        @account.make_current
        result_ticket = @account.tickets.find(ticket.id)
        expect(result_ticket.custom_field[dept_field.name][:id]).to eq(department_a.id)
      end
    end

    context 'when updating with custom department lookup from another client' do
      # Test Case [test-id: FS326839-API-089]
      it 'returns 400 with validation error', testID: 'TC-61822580' do
        # Create custom department field
        dept_field = create_ticket_lookup_field(
          field_alias: 'custom_department2',
          data_source: 5,  # 5 = departments (DATA_SOURCES[5] = [6, :departments, ...])
          workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
        )

        client_a = create_client(@account, name: 'Client A')
        client_b = create_client(@account, name: 'Client B')

        department_b = create_itil_department(
          account_id: @account.id,
          name: 'Department B',
          workspace_id: client_b.display_id
        )

        contact_a = add_new_user(@account, workspace_id: client_a.display_id)
        ticket = create_ticket(workspace_id: client_a.display_id, requester_id: contact_a.id)

        patch "/api/v2/tickets/#{ticket.display_id}",
          params: {
            ticket: {
              custom_fields: {
                dept_field.api_name => department_b.id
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

  describe 'PATCH /api/v2/tickets/:id - Valid token and permissions', account_mode: :msp do
    # Test Case [test-id: FS326839-API-070]
    it 'returns 200 when API is called with valid token and update permission', testID: 'TC-61822564' do
      # Create location field
      location_field = create_ticket_lookup_field(
        field_alias: 'custom_location_auth',
        data_source: 0,  # 0 = locations (DATA_SOURCES[0] = [1, :locations, ...])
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
      ticket = create_ticket(workspace_id: client_a.display_id, requester_id: contact_a.id)

      patch "/api/v2/tickets/#{ticket.display_id}",
        params: {
          ticket: {
            custom_fields: {
              location_field.api_name => location_a.id
            }
          }
        },
        headers: auth_headers,
        as: :json

      expect(response).to have_http_status(:ok)

      @account.make_current
      result_ticket = @account.tickets.find(ticket.id)
      expect(result_ticket.custom_field[location_field.name][:id]).to eq(location_a.id)
    end
  end

  describe 'PATCH /api/v2/tickets/:id - Local (client-specific) custom lookup', account_mode: :msp do
    context 'when updating with local custom lookup from other client' do
      # Test Case [test-id: FS326839-API-062]
      it 'returns 400 validation error', testID: 'TC-61822558' do
        client_a = create_client(@account, name: 'Client A')
        client_b = create_client(@account, name: 'Client B')

        # Create client-scoped custom location field
        local_lookup_field = create_ticket_lookup_field(
          field_alias: 'local_location',
          data_source: 0,  # 0 = locations (DATA_SOURCES[0] = [1, :locations, ...])
          workspace_id: client_a.display_id  # Client-scoped field
        )

        # Create location for client B
        location_b = Cmdb::Location.create!(
          account_id: @account.id,
          name: 'Location B',
          workspace_id: client_b.display_id
        )

        contact_a = add_new_user(@account, workspace_id: client_a.display_id)
        ticket = create_ticket(workspace_id: client_a.display_id, requester_id: contact_a.id)

        patch "/api/v2/tickets/#{ticket.display_id}",
          params: {
            ticket: {
              custom_fields: {
                local_lookup_field.api_name => location_b.id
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

  private

  def json_response
    JSON.parse(response.body)
  end
end
