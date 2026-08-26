# frozen_string_literal: true

# Integration tests for FS-326839: Bulk update client-scoped lookups & department
# Test Case Coverage: Private API bulk update (200, 207, 400 scenarios)

require 'integration_spec_helper'

RSpec.describe 'Bulk Update API - Client-scoped Department and Lookups', type: :request, msp: true do
  include FactoryBot::Syntax::Methods
  include Integration::BaseApiHelper
  include Integration::Core::TicketApiHelper
  include ClientHelper
  include WorkspacesHelper
  include Itil::ItilModuleHelper
  include TicketHelper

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

  describe 'Bulk update with department_id - MSP Mode', account_mode: :msp do
    context 'when all tickets are from the same client with valid department' do
      # Test Case [test-id: FS326839-API-003]
      it 'returns 200 and updates all tickets successfully', testID: 'TC-61822508' do
        # Create client using helper
        client_a = create_client(@account, name: 'Client A')
        department_a = create_itil_department(
          account_id: @account.id,
          name: 'Department A',
          workspace_id: client_a.display_id
        )

        # Create tickets using helper (properly creates MSP tickets)
        ticket1 = create_ticket(workspace_id: client_a.display_id)
        ticket2 = create_ticket(workspace_id: client_a.display_id)

        # Bulk update department (private API)
        Sidekiq::Testing.inline! do
          put '/api/_/bulk_ticket_actions/update_multiple',
            params: {
              ids: [ticket1.display_id, ticket2.display_id],
              department_id: department_a.id
            },
            headers: api_headers,
            as: :json

          expect(response).to have_http_status(:ok), "Bulk update failed: #{response.status} - #{response.body}"
        end

        # Verify tickets updated
        expect(ticket1.reload.department_id).to eq(department_a.id)
        expect(ticket2.reload.department_id).to eq(department_a.id)
      end
    end

    context 'when department_id is invalid' do
      # Test Case [test-id: FS326839-API-004]
      it 'returns 400 with appropriate error message', testID: %w[TC-61822509 TC-61822513] do
        client_a = create_client(@account, name: 'Client A')

        # Create ticket using helper (properly creates MSP ticket)
        ticket = create_ticket(workspace_id: client_a.display_id)

        # Bulk update with invalid department (private API)
        put '/api/_/bulk_ticket_actions/update_multiple',
          params: {
            ids: [ticket.display_id],
            department_id: 999999
          },
          headers: api_headers,
          as: :json

        expect(response).to have_http_status(:bad_request)
        response_body = JSON.parse(response.body)
        expect(response_body['errors']).to be_present
      end
    end

    context 'when tickets are from different clients' do
      # Test Case [test-id: FS326839-API-005]
      it 'returns 207 with partial success and violated_department_client error', testID: 'TC-61822510' do
        client_a = create_client(@account, name: 'Client A')
        client_b = create_client(@account, name: 'Client B')
        department_a = create_itil_department(
          account_id: @account.id,
          name: 'Department A',
          workspace_id: client_a.display_id
        )

        # Create tickets using helper (properly creates MSP tickets)
        ticket_a = create_ticket(workspace_id: client_a.display_id)
        ticket_b = create_ticket(workspace_id: client_b.display_id)

        # Bulk update with department from client A (private API)
        Sidekiq::Testing.inline! do
          put '/api/_/bulk_ticket_actions/update_multiple',
            params: {
              ids: [ticket_a.display_id, ticket_b.display_id],
              department_id: department_a.id
            },
            headers: api_headers,
            as: :json

          expect(response).to have_http_status(:multi_status)
          response_body = JSON.parse(response.body)

          # Check for partial success
          expect(response_body['success_count']).to be > 0
          expect(response_body['failed_count']).to be > 0

          errors = response_body['errors']
          expect(errors).to be_an(Array)
          expect(errors.first['code']).to eq('violated_department_client')
          expect(errors.first['ids']).to include(ticket_b.display_id)
        end

        # Verify only ticket A was updated
        expect(ticket_a.reload.department_id).to eq(department_a.id)
        expect(ticket_b.reload.department_id).not_to eq(department_a.id)
      end
    end

    context 'when tickets are from more than two clients' do
      # Test Case [test-id: FS326839-API-006]
      it 'returns 207 with correct failed count and all failed ticket ids', testID: 'TC-61822511' do
        client_a = create_client(@account, name: 'Client A')
        client_b = create_client(@account, name: 'Client B')
        client_c = create_client(@account, name: 'Client C')
        department_a = create_itil_department(
          account_id: @account.id,
          name: 'Department A',
          workspace_id: client_a.display_id
        )

        ticket_a = create_ticket(workspace_id: client_a.display_id)
        ticket_b = create_ticket(workspace_id: client_b.display_id)
        ticket_c = create_ticket(workspace_id: client_c.display_id)

        Sidekiq::Testing.inline! do
          put '/api/_/bulk_ticket_actions/update_multiple',
            params: {
              ids: [ticket_a.display_id, ticket_b.display_id, ticket_c.display_id],
              department_id: department_a.id
            },
            headers: api_headers,
            as: :json

          expect(response).to have_http_status(:multi_status)
          response_body = JSON.parse(response.body)
          expect(response_body['success_count']).to eq(1)
          expect(response_body['failed_count']).to eq(2)

          errors = response_body['errors']
          expect(errors.first['code']).to eq('violated_department_client')
          expect(errors.first['ids']).to match_array([ticket_b.display_id, ticket_c.display_id])
        end

        expect(ticket_a.reload.department_id).to eq(department_a.id)
        expect(ticket_b.reload.department_id).not_to eq(department_a.id)
        expect(ticket_c.reload.department_id).not_to eq(department_a.id)
      end
    end
  end

  describe 'Bulk update with custom lookup fields - MSP Mode', account_mode: :msp do
    context 'when custom lookup value is from different client' do
      # Test Case [test-id: FS326839-API-007]
      it 'returns 207 with violated_custom_field_client error', testID: 'TC-61822512' do
        location_field = create_ticket_lookup_field(
          field_alias: 'custom_location_bulk',
          data_source: 0,
          workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
        )

        client_a = create_client(@account, name: 'Client A')
        client_b = create_client(@account, name: 'Client B')

        location_a = Cmdb::Location.create!(
          account_id: @account.id,
          name: 'Location A',
          workspace_id: client_a.display_id
        )

        ticket_a = create_ticket(workspace_id: client_a.display_id)
        ticket_b = create_ticket(workspace_id: client_b.display_id)

        Sidekiq::Testing.inline! do
          put '/api/_/bulk_ticket_actions/update_multiple',
            params: {
              ids: [ticket_a.display_id, ticket_b.display_id],
              custom_fields: {
                location_field.api_name => location_a.id
              }
            },
            headers: api_headers,
            as: :json

          expect(response).to have_http_status(:multi_status)
          response_body = JSON.parse(response.body)
          expect(response_body['success_count']).to eq(1)
          expect(response_body['failed_count']).to eq(1)

          errors = response_body['errors']
          expect(errors.first['code']).to eq('violated_custom_field_client')
          expect(errors.first['description']).to be_present
          expect(errors.first['ids']).to include(ticket_b.display_id)
        end
      end
    end

    context 'when custom lookup value is invalid' do
      # Test Case [test-id: FS326839-API-009]
      it 'returns error response with validation error', testID: 'TC-61822514' do
        location_field = create_ticket_lookup_field(
          field_alias: 'custom_location_invalid',
          data_source: 0,
          workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
        )

        client_a = create_client(@account, name: 'Client A')
        ticket = create_ticket(workspace_id: client_a.display_id)

        put '/api/_/bulk_ticket_actions/update_multiple',
          params: {
            ids: [ticket.display_id],
            custom_fields: {
              location_field.api_name => 999999
            }
          },
          headers: api_headers,
          as: :json

        expect(response.status).to be_in([400, 207])
        response_body = JSON.parse(response.body)
        expect(response_body['errors']).to be_present
      end
    end

    context 'when custom lookup value is from deleted entity' do
      # Test Case [test-id: FS326839-API-010]
      it 'returns error with validation error', testID: 'TC-61822514' do
        location_field = create_ticket_lookup_field(
          field_alias: 'custom_location_deleted',
          data_source: 0,
          workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
        )

        client_a = create_client(@account, name: 'Client A')
        deleted_location = Cmdb::Location.create!(
          account_id: @account.id,
          name: 'Deleted Location',
          workspace_id: client_a.display_id
        )
        deleted_location_id = deleted_location.id
        deleted_location.destroy

        ticket = create_ticket(workspace_id: client_a.display_id)

        put '/api/_/bulk_ticket_actions/update_multiple',
          params: {
            ids: [ticket.display_id],
            custom_fields: {
              location_field.api_name => deleted_location_id
            }
          },
          headers: api_headers,
          as: :json

        expect(response.status).to be_in([400, 207])
        response_body = JSON.parse(response.body)
        expect(response_body['errors']).to be_present
      end
    end

    context 'when mixed valid and invalid custom field values per ticket' do
      # Test Case [test-id: FS326839-API-011]
      it 'returns 207 with partial success and errors for invalid tickets', testID: 'TC-61822515' do
        location_field = create_ticket_lookup_field(
          field_alias: 'custom_location_mixed',
          data_source: 0,
          workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
        )

        client_a = create_client(@account, name: 'Client A')
        client_b = create_client(@account, name: 'Client B')

        location_a = Cmdb::Location.create!(
          account_id: @account.id,
          name: 'Location A',
          workspace_id: client_a.display_id
        )

        ticket_a = create_ticket(workspace_id: client_a.display_id)
        ticket_b = create_ticket(workspace_id: client_b.display_id)

        Sidekiq::Testing.inline! do
          put '/api/_/bulk_ticket_actions/update_multiple',
            params: {
              ids: [ticket_a.display_id, ticket_b.display_id],
              custom_fields: {
                location_field.api_name => location_a.id
              }
            },
            headers: api_headers,
            as: :json

          expect(response).to have_http_status(:multi_status)
          response_body = JSON.parse(response.body)
          expect(response_body['success_count']).to eq(1)
          expect(response_body['failed_count']).to eq(1)
          expect(response_body['errors'].first['code']).to eq('violated_custom_field_client')
        end
      end
    end
  end

  describe 'Bulk update with multiple custom lookups - MSP Mode', account_mode: :msp do
    context 'when both custom lookups are from same client' do
      # Test Case [test-id: FS326839-API-039]
      it 'updates both fields successfully', testID: 'TC-61822539' do
        # Custom fields with same client scope aren't applicable for bulk operation.
        # In real scenarios, UI Shows only the global fields for bulk operation.
        # So use global field.
        location_field = create_ticket_lookup_field(
          field_alias: 'custom_location_multi',
          data_source: 0,
          workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
        )
        contact_field = create_ticket_lookup_field(
          field_alias: 'custom_contact_multi',
          data_source: 1,
          workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
        )

        client_a = create_client(@account, name: 'Client A')

        location_a = Cmdb::Location.create!(
          account_id: @account.id,
          name: 'Location A',
          workspace_id: client_a.display_id
        )
        contact_a = add_new_user(@account, workspace_id: client_a.display_id)

        ticket1 = create_ticket(workspace_id: client_a.display_id)
        ticket2 = create_ticket(workspace_id: client_a.display_id)

        Sidekiq::Testing.inline! do
          put '/api/_/bulk_ticket_actions/update_multiple',
            params: {
              ids: [ticket1.display_id, ticket2.display_id],
              custom_fields: {
                location_field.api_name => location_a.id,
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
        result_ticket1 = @account.tickets.find(ticket1.id)
        result_ticket2 = @account.tickets.find(ticket2.id)
        expect(result_ticket1.custom_field[location_field.name][:id]).to eq(location_a.id)
        expect(result_ticket1.custom_field[contact_field.name][:id]).to eq(contact_a.id)
        expect(result_ticket2.custom_field[location_field.name][:id]).to eq(location_a.id)
        expect(result_ticket2.custom_field[contact_field.name][:id]).to eq(contact_a.id)
      end
    end

    context 'when both custom lookups are from different client' do
      # Test Case [test-id: FS326839-API-040]
      it 'returns 207 with violated_custom_field_client error for both fields', testID: 'TC-61822540' do
        location_field = create_ticket_lookup_field(
          field_alias: 'custom_location_both',
          data_source: 0,
          workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
        )
        contact_field = create_ticket_lookup_field(
          field_alias: 'custom_contact_both',
          data_source: 1,
          workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
        )

        client_a = create_client(@account, name: 'Client A')
        client_b = create_client(@account, name: 'Client B')

        location_a = Cmdb::Location.create!(
          account_id: @account.id,
          name: 'Location A',
          workspace_id: client_a.display_id
        )
        contact_a = add_new_user(@account, workspace_id: client_a.display_id)

        ticket_a = create_ticket(workspace_id: client_a.display_id)
        ticket_b = create_ticket(workspace_id: client_b.display_id)

        Sidekiq::Testing.inline! do
          put '/api/_/bulk_ticket_actions/update_multiple',
            params: {
              ids: [ticket_a.display_id, ticket_b.display_id],
              custom_fields: {
                location_field.api_name => location_a.id,
                contact_field.api_name => contact_a.id
              }
            },
            headers: headers,
            as: :json

          puts "DEBUG RESPONSE STATUS: #{response.status}"
          puts "DEBUG RESPONSE BODY: #{response.body}"
          puts "DEBUG LOCATION FIELD API NAME: #{location_field.api_name}"
          puts "DEBUG CONTACT FIELD API NAME: #{contact_field.api_name}"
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

        # Verify only ticket A was updated with client-scoped field
        ticket_a.reload
        @account.make_current
        ticket_a_result = @account.tickets.find(ticket_a.id)
        expect(ticket_a_result.custom_field[contact_field.name][:id]).to eq(contact_a.id)
      end
    end
  end

  describe 'Bulk update with department and custom lookup together - MSP Mode', account_mode: :msp do
    context 'when both department and custom lookup are from same client' do
      # Test Case [test-id: FS326839-API-037]
      it 'updates both fields successfully', testID: 'TC-61822537' do
        location_field = create_ticket_lookup_field(
          field_alias: 'custom_location_dept',
          data_source: 0,
          workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
        )

        client_a = create_client(@account, name: 'Client A')

        department_a = create_itil_department(
          account_id: @account.id,
          name: 'Department A',
          workspace_id: client_a.display_id
        )
        location_a = Cmdb::Location.create!(
          account_id: @account.id,
          name: 'Location A',
          workspace_id: client_a.display_id
        )

        ticket1 = create_ticket(workspace_id: client_a.display_id)
        ticket2 = create_ticket(workspace_id: client_a.display_id)

        Sidekiq::Testing.inline! do
          put '/api/_/bulk_ticket_actions/update_multiple',
            params: {
              ids: [ticket1.display_id, ticket2.display_id],
              department_id: department_a.id,
              custom_fields: {
                location_field.api_name => location_a.id
              }
            },
            headers: headers,
            as: :json

          expect(response).to have_http_status(:ok), "Bulk update: #{response.status} - #{response.body}"
        end

        ticket1.reload
        ticket2.reload
        expect(ticket1.department_id).to eq(department_a.id)
        expect(ticket2.department_id).to eq(department_a.id)

        @account.make_current
        result_ticket1 = @account.tickets.find(ticket1.id)
        result_ticket2 = @account.tickets.find(ticket2.id)
        expect(result_ticket1.custom_field[location_field.name][:id]).to eq(location_a.id)
        expect(result_ticket2.custom_field[location_field.name][:id]).to eq(location_a.id)
      end
    end

    context 'when both are from different client' do
      # Test Case [test-id: FS326839-API-038]
      it 'returns 207 with partial success for both Department and custom field violations', testID: 'TC-61822538' do
        location_field = create_ticket_lookup_field(
          field_alias: 'custom_location_dept_diff',
          data_source: 0,
          workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
        )

        client_a = create_client(@account, name: 'Client A')
        client_b = create_client(@account, name: 'Client B')

        department_a = create_itil_department(
          account_id: @account.id,
          name: 'Department A',
          workspace_id: client_a.display_id
        )
        location_a = Cmdb::Location.create!(
          account_id: @account.id,
          name: 'Location A',
          workspace_id: client_a.display_id
        )

        ticket_a = create_ticket(workspace_id: client_a.display_id)
        ticket_b = create_ticket(workspace_id: client_b.display_id)

        Sidekiq::Testing.inline! do
          put '/api/_/bulk_ticket_actions/update_multiple',
            params: {
              ids: [ticket_a.display_id, ticket_b.display_id],
              department_id: department_a.id,
              custom_fields: {
                location_field.api_name => location_a.id
              }
            },
            headers: api_headers,
            as: :json

          expect(response).to have_http_status(:multi_status)
          response_body = JSON.parse(response.body)

          expect(response_body['success_count']).to be > 0
          expect(response_body['failed_count']).to be > 0

          errors = response_body['errors']
          expect(errors).to be_an(Array)
          expect(errors.first['ids']).to include(ticket_b.display_id)
        end

        expect(ticket_a.reload.department_id).to eq(department_a.id)
        expect(ticket_b.reload.department_id).not_to eq(department_a.id)
      end
    end
  end

  describe 'Same department name in both clients - MSP Mode', account_mode: :msp do
    # Test Case [test-id: FS326839-API-041]
    it 'only updates tickets of the client whose department value was chosen', testID: 'TC-61822541' do
      client_a = create_client(@account, name: 'Client A')
      client_b = create_client(@account, name: 'Client B')

      dept_hr_a = create_itil_department(
        account_id: @account.id,
        name: 'HR',
        workspace_id: client_a.display_id
      )
      create_itil_department(
        account_id: @account.id,
        name: 'HR',
        workspace_id: client_b.display_id
      )

      ticket_a = create_ticket(workspace_id: client_a.display_id)
      ticket_b = create_ticket(workspace_id: client_b.display_id)

      Sidekiq::Testing.inline! do
        put '/api/_/bulk_ticket_actions/update_multiple',
          params: {
            ids: [ticket_a.display_id, ticket_b.display_id],
            department_id: dept_hr_a.id
          },
          headers: api_headers,
          as: :json

        expect(response).to have_http_status(:multi_status)
        response_body = JSON.parse(response.body)

        expect(response_body['success_count']).to be > 0
        expect(response_body['failed_count']).to be > 0

        errors = response_body['errors']
        expect(errors).to be_an(Array)
        expect(errors.first['code']).to eq('violated_department_client')
        expect(errors.first['ids']).to include(ticket_b.display_id)
      end

      ticket_a.reload
      ticket_b.reload
      expect(ticket_a.department_id).to eq(dept_hr_a.id)
      expect(ticket_b.department_id).not_to eq(dept_hr_a.id)
    end
  end

  private

  def json_response
    JSON.parse(response.body)
  end
end
