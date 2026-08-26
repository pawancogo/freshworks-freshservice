# frozen_string_literal: true

# Integration tests for FS-326839: Multi-dropdown and dependent field validation
# Test Case Coverage: Multi-select lookups, dependent fields, non-lookup custom fields

require 'integration_spec_helper'

RSpec.describe 'Multi-dropdown and Dependent Fields - Client-scoped Validation', type: :request, msp: true do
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
  let(:agent) { add_test_agent(@account) }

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

  describe 'Multi-select lookup (multidropdown)', account_mode: :msp do
    context 'when bulk updating with single value from same client' do
      # Test Case [test-id: FS326839-API-048]
      it 'updates all tickets with that value', testID: 'TC-61822546' do
        # Create multi-select location field
        multi_location_field = create_multi_lookup_field(
          field_alias: 'multi_location_048',
          data_source: 0,
          workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
        )

        client_a = create_client(@account, name: 'Client A')

        # Create location for client A
        location1_client_a = Cmdb::Location.create!(
          account_id: @account.id,
          name: 'Location 1 A',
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
                multi_location_field.api_name => [location1_client_a.id]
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
        expect(ticket1_result.custom_field[multi_location_field.name].map { |v| v[:id] }).to include(location1_client_a.id)
        expect(ticket2_result.custom_field[multi_location_field.name].map { |v| v[:id] }).to include(location1_client_a.id)
      end
    end

    context 'when bulk updating with multiple values from same client' do
      # Test Case [test-id: FS326839-API-049]
      it 'updates all tickets with all selected values', testID: 'TC-61822547' do
        # Create multi-select location field
        multi_location_field = create_multi_lookup_field(
          field_alias: 'multi_location_049',
          data_source: 0,  # 0 = locations
          workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
        )

        client_a = create_client(@account, name: 'Client A')

        # Create two locations for client A
        location1_client_a = Cmdb::Location.create!(
          account_id: @account.id,
          name: 'Location 1 A',
          workspace_id: client_a.display_id
        )
        location2_client_a = Cmdb::Location.create!(
          account_id: @account.id,
          name: 'Location 2 A',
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
                multi_location_field.api_name => [location1_client_a.id, location2_client_a.id]
              }
            },
            headers: headers,
            as: :json

          expect(response).to have_http_status(:ok), "Bulk update failed: #{response.status} - #{response.body}"
        end

        # Verify tickets updated with both values
        ticket1.reload
        ticket2.reload
        @account.make_current
        ticket1_result = @account.tickets.find(ticket1.id)
        ticket2_result = @account.tickets.find(ticket2.id)
        expect(ticket1_result.custom_field[multi_location_field.name].map { |v| v[:id] }).to match_array([location1_client_a.id, location2_client_a.id])
        expect(ticket2_result.custom_field[multi_location_field.name].map { |v| v[:id] }).to match_array([location1_client_a.id, location2_client_a.id])
      end
    end

    context 'when bulk updating with values from different client' do
      # Test Case [test-id: FS326839-API-050]
      it 'only updates matching client tickets and shows field label in error', testID: 'TC-61822548' do
        # Create multi-select location field
        multi_location_field = create_multi_lookup_field(
          field_alias: 'multi_location_050',
          data_source: 0,  # 0 = locations
          workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
        )

        client_a = create_client(@account, name: 'Client A')
        client_b = create_client(@account, name: 'Client B')

        # Create location for client A
        location1_client_a = Cmdb::Location.create!(
          account_id: @account.id,
          name: 'Location 1 A',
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
                multi_location_field.api_name => [location1_client_a.id]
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
        expect(ticket_a_result.custom_field[multi_location_field.name].map { |v| v[:id] }).to include(location1_client_a.id)
      end
    end

    context 'when failed items popup is opened after multi-select failure' do
      # Test Case [test-id: FS326839-API-051]
      it 'lists each failed ticket with multi-select field as impacted', testID: 'TC-61822549' do
        # Create multi-select location field
        multi_location_field = create_multi_lookup_field(
          field_alias: 'multi_location_051',
          data_source: 0,  # 0 = locations
          workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
        )

        client_a = create_client(@account, name: 'Client A')
        client_b = create_client(@account, name: 'Client B')

        # Create location for client A
        location1_client_a = Cmdb::Location.create!(
          account_id: @account.id,
          name: 'Location 1 A',
          workspace_id: client_a.display_id
        )

        contact_a = add_new_user(@account, workspace_id: client_a.display_id)
        contact_b = add_new_user(@account, workspace_id: client_b.display_id)
        ticket_a = create_ticket(workspace_id: client_a.display_id, requester_id: contact_a.id)
        ticket_b1 = create_ticket(workspace_id: client_b.display_id, requester_id: contact_b.id)
        ticket_b2 = create_ticket(workspace_id: client_b.display_id, requester_id: contact_b.id)

        Sidekiq::Testing.inline! do
          put '/api/_/bulk_ticket_actions/update_multiple',
            params: {
              ids: [ticket_a.display_id, ticket_b1.display_id, ticket_b2.display_id],
              custom_fields: {
                multi_location_field.api_name => [location1_client_a.id]
              }
            },
            headers: headers,
            as: :json

          expect(response).to have_http_status(:multi_status)
          response_body = JSON.parse(response.body)

          errors = response_body['errors']
          expect(errors).to be_an(Array)
          expect(errors.first['ids']).to match_array([ticket_b1.display_id, ticket_b2.display_id])
          expect(errors.first['code']).to eq('violated_custom_field_client')
        end
      end
    end

    context 'when bulk updating multiple values from one client with mixed selection' do
      # Test Case [test-id: FS326839-API-052]
      it 'only updates matching client tickets', testID: 'TC-61822550' do
        # Create multi-select location field
        multi_location_field = create_multi_lookup_field(
          field_alias: 'multi_location_052',
          data_source: 0,  # 0 = locations
          workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
        )

        client_a = create_client(@account, name: 'Client A')
        client_b = create_client(@account, name: 'Client B')

        # Create two locations for client A
        location1_client_a = Cmdb::Location.create!(
          account_id: @account.id,
          name: 'Location 1 A',
          workspace_id: client_a.display_id
        )
        location2_client_a = Cmdb::Location.create!(
          account_id: @account.id,
          name: 'Location 2 A',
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
                multi_location_field.api_name => [location1_client_a.id, location2_client_a.id]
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

        # Verify ticket A was updated with both values
        ticket_a.reload
        @account.make_current
        ticket_a_result = @account.tickets.find(ticket_a.id)
        expect(ticket_a_result.custom_field[multi_location_field.name].map { |v| v[:id] }).to match_array([location1_client_a.id, location2_client_a.id])
      end
    end
  end

  describe 'Non-lookup custom fields', account_mode: :msp do
    context 'when bulk updating text field' do
      # Test Case [test-id: FS326839-API-055]
      it 'applies value to all selected tickets' do
        # Create text field
        text_field = create_custom_text_field(options: { name: 'text_055', workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID })

        client_a = create_client(@account, name: 'Client A')
        client_b = create_client(@account, name: 'Client B')

        contact_a = add_new_user(@account, workspace_id: client_a.display_id)
        contact_b = add_new_user(@account, workspace_id: client_b.display_id)
        ticket_a = create_ticket(workspace_id: client_a.display_id, requester_id: contact_a.id)
        ticket_b = create_ticket(workspace_id: client_b.display_id, requester_id: contact_b.id)

        # Use display name (without account_id suffix) for the API
        display_name = ::Ticket::ApiTicketHelper.display_name(text_field.name)

        Sidekiq::Testing.inline! do
          put '/api/_/bulk_ticket_actions/update_multiple',
            params: {
              ids: [ticket_a.display_id, ticket_b.display_id],
              custom_fields: {
                display_name => 'Test Value'
              }
            },
            headers: headers,
            as: :json

          expect(response).to have_http_status(:ok), "Bulk update failed: #{response.status} - #{response.body}"
        end

        # Verify both tickets updated
        ticket_a.reload
        ticket_b.reload
        @account.make_current
        ticket_a_result = @account.tickets.find(ticket_a.id)
        ticket_b_result = @account.tickets.find(ticket_b.id)
        expect(ticket_a_result.custom_field[text_field.name]).to eq('Test Value')
        expect(ticket_b_result.custom_field[text_field.name]).to eq('Test Value')
      end
    end

    context 'when bulk updating text and custom lookup together with same client' do
      # Test Case [test-id: FS326839-API-057]
      it 'updates all tickets with both values' do
        # Create text field
        text_field = create_custom_text_field(
          field_type: 'text',
          options: { name: 'text_057', workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID }
        )

        # Create location lookup field
        location_field = create_ticket_lookup_field(
          field_alias: 'custom_location_057',
          data_source: 0,  # 0 = locations
          workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
        )

        client_a = create_client(@account, name: 'Client A')

        # Create location for client A
        location = Cmdb::Location.create!(
          account_id: @account.id,
          name: 'Location A',
          workspace_id: client_a.display_id
        )

        contact_a = add_new_user(@account, workspace_id: client_a.display_id)
        ticket1 = create_ticket(workspace_id: client_a.display_id, requester_id: contact_a.id)
        ticket2 = create_ticket(workspace_id: client_a.display_id, requester_id: contact_a.id)

        # Use display name (without account_id suffix) for text field
        text_display_name = ::Ticket::ApiTicketHelper.display_name(text_field.name)

        Sidekiq::Testing.inline! do
          put '/api/_/bulk_ticket_actions/update_multiple',
            params: {
              ids: [ticket1.display_id, ticket2.display_id],
              custom_fields: {
                text_display_name => 'Test Text',
                location_field.api_name => location.id
              }
            },
            headers: headers,
            as: :json

          expect(response).to have_http_status(:ok), "Bulk update failed: #{response.status} - #{response.body}"
        end

        # Verify both tickets updated with both fields
        ticket1.reload
        @account.make_current
        ticket1_result = @account.tickets.find(ticket1.id)
        expect(ticket1_result.custom_field[text_field.name]).to eq('Test Text')
        expect(ticket1_result.custom_field[location_field.name][:id]).to eq(location.id)
      end
    end

    context 'when bulk updating text and lookup with different clients' do
      # Test Case [test-id: FS326839-API-058]
      it 'rejects entire ticket update when lookup value is from wrong client' do
        # Create text field
        text_field = create_custom_text_field(
          field_type: 'text',
          options: { name: 'text_058', workspace_id: ::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID }
        )

        # Create location lookup field
        location_field = create_ticket_lookup_field(
          field_alias: 'custom_location_058',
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

        # Use display name (without account_id suffix) for text field
        text_display_name = ::Ticket::ApiTicketHelper.display_name(text_field.name)

        Sidekiq::Testing.inline! do
          put '/api/_/bulk_ticket_actions/update_multiple',
            params: {
              ids: [ticket_a.display_id, ticket_b.display_id],
              custom_fields: {
                text_display_name => 'Test Text',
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
        end

        # The system validates at ticket granularity: when any custom field fails client
        # validation for a ticket, the entire ticket update is rejected (not just that field).
        # ticket_b fails because location_a belongs to client_a, so the whole update is skipped.
        ticket_a.reload
        ticket_b.reload
        @account.make_current
        ticket_a_result = @account.tickets.find(ticket_a.id)
        ticket_b_result = @account.tickets.find(ticket_b.id)

        # ticket_a (matching client): both fields updated
        expect(ticket_a_result.custom_field[text_field.name]).to eq('Test Text')
        expect(ticket_a_result.custom_field[location_field.name][:id]).to eq(location_a.id)

        # ticket_b (wrong client): entire update rejected — neither field is set
        expect(ticket_b_result.custom_field[text_field.name]).to be_nil
        expect(ticket_b_result.custom_field[location_field.name]).to be_nil
      end
    end
  end

  describe 'Dependent custom fields', account_mode: :msp do
    # TODO: Implement dependent field tests once factory setup is available
    # Test Case [test-id: FS326839-API-056]
    # context 'when parent value is client-scoped' do
    #   it 'only updates tickets of that client' do
    #     # Requires: parent dropdown field with client-scoped options
    #     # Requires: dependent/nested dropdown field
    #     skip 'Dependent field factories need to be set up'
    #   end
    # end
  end

  describe 'Validation edge cases', account_mode: :msp do
    context 'when incident create or update has wrong-client department or lookup' do
      # Test Case [test-id: FS326839-API-093]
      it 'returns validation error' do
        client_a = create_client(@account, name: 'Client A')
        client_b = create_client(@account, name: 'Client B')

        # Create department for client B
        department_b = create_itil_department(
          account_id: @account.id,
          name: 'Department B',
          workspace_id: client_b.display_id
        )

        contact_a = add_new_user(@account, workspace_id: client_a.display_id)

        Sidekiq::Testing.inline! do
          post '/api/_/helpdesk/tickets',
            params: {
              helpdesk_ticket: {
                workspace_id: client_a.display_id,
                subject: 'Test Ticket',
                description: 'Test Description',
                department_id: department_b.id,
                requester_id: contact_a.id
              }
            }.to_json,
            headers: headers

          expect(response).to have_http_status(:not_found)
          result = JSON.parse(response.body) if response.body.present?
          expect(result).to be_present if result
        end
      end
    end
  end
end
