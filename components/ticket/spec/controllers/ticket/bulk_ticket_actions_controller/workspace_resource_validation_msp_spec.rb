# frozen_string_literal: true
require_relative '../../../spec_helper'

module Ticket
  RSpec.describe BulkTicketActionsController, type: :controller, v2_controller: true do
    routes { Ticket::Engine.routes }
    include(::Ticket::TicketsTestHelper)
    include ::WorkspaceHelper
    include ControllerTestHelper
    include TimeTrackingServiceHelper
    include ClientHelper
    include WorkspacesHelper

    before do
      setup
      Sidekiq::Worker.clear_all
    end

    context 'workspace-specific resource validation for bulk updates' do
      include Cmdb::CmdbTestHelper
      include ::Ticket::TicketFieldsTestHelper
      include Itil::ItilModuleHelper

      context 'when account mode is MSP', account_mode: :msp do
        # Reuse existing clients from MSP seed data (display_ids 2 and 3)
        let(:msp_client1) { @account.workspaces.find_by(display_id: 2) || create_client(state: Workspace::WORKSPACE_STATE[:active]) }
        let(:msp_client2) { @account.workspaces.find_by(display_id: 3) || create_client(state: Workspace::WORKSPACE_STATE[:active]) }
        let(:msp_ticket1) { create_ticket(workspace_id: msp_client1.display_id) }
        let(:msp_ticket2) { create_ticket(workspace_id: msp_client1.display_id) }
        let(:msp_display_ids) { [msp_ticket1.display_id, msp_ticket2.display_id] }

        before do
          stub_private_api
          # Stub fields_initialize to prevent FakeFormserv HTTP calls when saving departments.
          # Also stub presence_of_required_fields to skip form-field validation entirely,
          # consistent with how the integration specs handle form-backed models.
          allow_any_instance_of(ActsAs::Form::Methods).to receive(:fields_initialize).and_return(true)
          allow_any_instance_of(Has::Field::ValidationMethods).to receive(:presence_of_required_fields).and_return(true)
          # Prevent the observer cascade (filter_observer_events → Admin::Observer::TicketWorker
          # runs inline → processes rules → may re-save tickets → further cascades).
          # Prevent dispatcher jobs on ticket create enqueuing inline workers.
          # These callbacks are irrelevant to workspace-resource validation correctness.
          allow_any_instance_of(Helpdesk::Ticket).to receive(:filter_observer_events)
          allow_any_instance_of(Helpdesk::Ticket).to receive(:pass_thro_biz_rules)
        end

        after do
          stub_public_api
        end

        context 'with department_id from different workspace' do
          let(:department_client1) { create_itil_department(workspace_id: msp_client1.display_id) }
          let(:department_client2) { create_itil_department(workspace_id: msp_client2.display_id) }

          it 'should fail bulk update when department belongs to different workspace' do
            params = { ids: msp_display_ids, department_id: department_client2.id }
            put(:update_multiple, construct_params(params))

            expect(response).to have_http_status(:multi_status)
            expect(parsed_response['success']).to eq('partial')
            expect(parsed_response['total_count']).to eq(2)
            expect(parsed_response['success_count']).to eq(0)
            expect(parsed_response['failed_count']).to eq(2)
            expect(parsed_response['errors'][0]['ids']).to eq(msp_display_ids)
            expect(parsed_response['errors'][0]['code']).to eq('violated_department_client')
            expect(msp_ticket1.reload.department_id).not_to eq(department_client2.id)
            expect(msp_ticket2.reload.department_id).not_to eq(department_client2.id)
          end

          it 'should succeed bulk update when department belongs to same workspace' do
            params = { ids: msp_display_ids, department_id: department_client1.id }

            Sidekiq::Testing.inline! do
              put(:update_multiple, construct_params(params))
            end

            expect(response).to have_http_status(:ok)
            expect(parsed_response['success']).to eq(true)
            expect(msp_ticket1.reload.department_id).to eq(department_client1.id)
            expect(msp_ticket2.reload.department_id).to eq(department_client1.id)
          end

          it 'should partially succeed when some tickets belong to same workspace and some to different' do
            ticket3 = create_ticket(workspace_id: msp_client2.display_id)
            mixed_display_ids = [msp_ticket1.display_id, msp_ticket2.display_id, ticket3.display_id]
            params = { ids: mixed_display_ids, department_id: department_client1.id }

            # Counts and error codes are determined by the synchronous validation phase
            # (before the worker is enqueued), so inline! is not needed to verify the HTTP outcome.
            put(:update_multiple, construct_params(params))

            expect(response).to have_http_status(:multi_status)
            expect(parsed_response['success']).to eq('partial')
            expect(parsed_response['total_count']).to eq(3)
            expect(parsed_response['success_count']).to eq(2)
            expect(parsed_response['failed_count']).to eq(1)
            expect(parsed_response['errors'][0]['ids']).to eq([ticket3.display_id])
            expect(parsed_response['errors'][0]['code']).to eq('violated_department_client')
          end
        end

        context 'with location via custom lookup field from different workspace' do
          let(:location_client1) { create_location(workspace_id: msp_client1.display_id) }
          let(:location_client2) { create_location(workspace_id: msp_client2.display_id) }
          let!(:lookup_field) do
            create_lookup_field(
              msp_client1.display_id,
              LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:locations].to_s,
              field_alias: 'test_location'
            )
          end

          before do
            @account.clear_ticket_fields_from_cache
            @account.reload
            msp_client1.make_current
          end

          it 'should fail bulk update when location belongs to different workspace' do
            field_name = lookup_field.name.split("_#{@account.id}").first
            params = { ids: msp_display_ids, custom_fields: { "#{field_name}": location_client2.id } }
            put(:update_multiple, construct_params(params))

            expect(response).to have_http_status(:multi_status)
            expect(parsed_response['success']).to eq('partial')
            expect(parsed_response['errors'][0]['ids']).to eq(msp_display_ids)
            expect(parsed_response['errors'][0]['code']).to eq('violated_custom_field_client')
          end

          it 'should succeed bulk update when location belongs to same workspace' do
            field_name = lookup_field.name.split("_#{@account.id}").first
            params = { ids: msp_display_ids, custom_fields: { "#{field_name}": location_client1.id } }

            put(:update_multiple, construct_params(params))

            expect(response).to have_http_status(:ok)
            expect(parsed_response['success']).to eq(true)
          end
        end

        context 'with department via custom lookup field from different workspace' do
          let(:department_client1) { create_itil_department(workspace_id: msp_client1.display_id) }
          let(:department_client2) { create_itil_department(workspace_id: msp_client2.display_id) }
          let!(:lookup_field) do
            create_lookup_field(
              msp_client1.display_id,
              LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:departments].to_s,
              field_alias: 'test_dept'
            )
          end

          before do
            @account.clear_ticket_fields_from_cache
            @account.reload
            msp_client1.make_current
          end

          it 'should fail bulk update when department lookup field belongs to different workspace' do
            field_name = lookup_field.name.split("_#{@account.id}").first
            params = { ids: msp_display_ids, custom_fields: { "#{field_name}": department_client2.id } }
            put(:update_multiple, construct_params(params))

            expect(response).to have_http_status(:multi_status)
            expect(parsed_response['success']).to eq('partial')
            expect(parsed_response['errors'][0]['ids']).to eq(msp_display_ids)
            expect(parsed_response['errors'][0]['code']).to eq('violated_custom_field_client')
          end

          it 'should succeed bulk update when department lookup field belongs to same workspace' do
            field_name = lookup_field.name.split("_#{@account.id}").first
            params = { ids: msp_display_ids, custom_fields: { "#{field_name}": department_client1.id } }

            put(:update_multiple, construct_params(params))

            expect(response).to have_http_status(:ok)
            expect(parsed_response['success']).to eq(true)
          end
        end

        context 'with multiple workspace-local resources from different workspaces' do
          let(:department_client1) { create_itil_department(workspace_id: msp_client1.display_id) }
          let(:department_client2) { create_itil_department(workspace_id: msp_client2.display_id) }
          let(:location_client1) { create_location(workspace_id: msp_client1.display_id) }
          let(:location_client2) { create_location(workspace_id: msp_client2.display_id) }
          let!(:location_lookup_field) do
            create_lookup_field(
              msp_client1.display_id,
              LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:locations].to_s,
              field_alias: 'test_location_multi'
            )
          end

          before do
            @account.clear_ticket_fields_from_cache
            @account.reload
            msp_client1.make_current
          end

          it 'should fail when both department_id and location lookup field belong to different workspace' do
            field_name = location_lookup_field.name.split("_#{@account.id}").first
            params = {
              ids: msp_display_ids,
              department_id: department_client2.id,
              custom_fields: { "#{field_name}": location_client2.id }
            }
            put(:update_multiple, construct_params(params))

            expect(response).to have_http_status(:multi_status)
            expect(parsed_response['success']).to eq('partial')
            expect(parsed_response['total_count']).to eq(2)
            expect(parsed_response['success_count']).to eq(0)
            expect(parsed_response['failed_count']).to eq(2)
            expect(parsed_response['errors'][0]['ids']).to eq(msp_display_ids)
            expect(parsed_response['errors'][0]['code']).to eq('violated_department_client')
          end

          it 'should succeed when both department_id and location lookup field belong to same workspace' do
            field_name = location_lookup_field.name.split("_#{@account.id}").first
            params = {
              ids: msp_display_ids,
              department_id: department_client1.id,
              custom_fields: { "#{field_name}": location_client1.id }
            }

            put(:update_multiple, construct_params(params))

            expect(response).to have_http_status(:ok)
            expect(parsed_response['success']).to eq(true)
          end
        end

        context 'with requester via custom lookup field from different workspace' do
          let(:requester_client1) { add_new_user(@account, workspace_id: msp_client1.display_id) }
          let(:requester_client2) { add_new_user(@account, workspace_id: msp_client2.display_id) }
          let!(:requester_lookup_field) do
            create_lookup_field(
              msp_client1.display_id,
              LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:requesters].to_s,
              field_alias: 'test_requester'
            )
          end

          before do
            @account.clear_ticket_fields_from_cache
            @account.reload
            msp_client1.make_current
          end

          it 'should fail bulk update when requester belongs to different workspace' do
            field_name = requester_lookup_field.name.split("_#{@account.id}").first
            params = { ids: msp_display_ids, custom_fields: { "#{field_name}": requester_client2.id } }
            put(:update_multiple, construct_params(params))

            expect(response).to have_http_status(:multi_status)
            expect(parsed_response['success']).to eq('partial')
            expect(parsed_response['errors'][0]['ids']).to eq(msp_display_ids)
            expect(parsed_response['errors'][0]['code']).to eq('violated_custom_field_client')
          end

          it 'should succeed bulk update when requester belongs to same workspace' do
            field_name = requester_lookup_field.name.split("_#{@account.id}").first
            params = { ids: msp_display_ids, custom_fields: { "#{field_name}": requester_client1.id } }

            put(:update_multiple, construct_params(params))

            expect(response).to have_http_status(:ok)
            expect(parsed_response['success']).to eq(true)
          end
        end

        context 'with all_users via custom lookup field from different workspaces' do
          let(:account_agent) { add_test_agent(@account) }
          let!(:all_users_lookup_field) do
            create_lookup_field(
              msp_client1.display_id,
              LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users].to_s,
              field_alias: 'test_all_users'
            )
          end

          before do
            @account.clear_ticket_fields_from_cache
            @account.reload
            msp_client1.make_current
          end

          it 'should succeed bulk update when all_users value is an account-wide agent' do
            field_name = all_users_lookup_field.name.split("_#{@account.id}").first
            params = { ids: msp_display_ids, custom_fields: { "#{field_name}": account_agent.id } }

            put(:update_multiple, construct_params(params))

            expect(response).to have_http_status(:ok)
            expect(parsed_response['success']).to eq(true)
          end
        end

        context 'with all MSP local resources (department_id, location, requester) from different workspaces' do
          let(:department_client1) { create_itil_department(workspace_id: msp_client1.display_id) }
          let(:department_client2) { create_itil_department(workspace_id: msp_client2.display_id) }
          let(:location_client1) { create_location(workspace_id: msp_client1.display_id) }
          let(:location_client2) { create_location(workspace_id: msp_client2.display_id) }
          let(:requester_client1) { add_new_user(@account, workspace_id: msp_client1.display_id) }
          let(:requester_client2) { add_new_user(@account, workspace_id: msp_client2.display_id) }
          let!(:location_lookup_field) do
            create_lookup_field(
              msp_client1.display_id,
              LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:locations].to_s,
              field_alias: 'test_loc_all'
            )
          end
          let!(:requester_lookup_field) do
            create_lookup_field(
              msp_client1.display_id,
              LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:requesters].to_s,
              field_alias: 'test_req_all'
            )
          end

          before do
            @account.clear_ticket_fields_from_cache
            @account.reload
            msp_client1.make_current
          end

          it 'should fail when all MSP local resources belong to different workspace' do
            display_ids = [msp_ticket1.display_id, msp_ticket2.display_id]
            location_field = location_lookup_field.name.split("_#{@account.id}").first
            requester_field = requester_lookup_field.name.split("_#{@account.id}").first
            params = {
              ids: display_ids,
              department_id: department_client2.id,
              custom_fields: {
                "#{location_field}": location_client2.id,
                "#{requester_field}": requester_client2.id
              }
            }
            put(:update_multiple, construct_params(params))

            expect(response).to have_http_status(:multi_status)
            expect(parsed_response['success']).to eq('partial')
            expect(parsed_response['total_count']).to eq(2)
            expect(parsed_response['success_count']).to eq(0)
            expect(parsed_response['failed_count']).to eq(2)
            expect(parsed_response['errors'][0]['ids']).to eq(display_ids)
            expect(parsed_response['errors'][0]['code']).to eq('violated_department_client')
          end

          it 'should succeed when all MSP local resources belong to same workspace' do
            display_ids = [msp_ticket1.display_id, msp_ticket2.display_id]
            location_field = location_lookup_field.name.split("_#{@account.id}").first
            requester_field = requester_lookup_field.name.split("_#{@account.id}").first
            params = {
              ids: display_ids,
              department_id: department_client1.id,
              custom_fields: {
                "#{location_field}": location_client1.id,
                "#{requester_field}": requester_client1.id
              }
            }

            put(:update_multiple, construct_params(params))

            expect(response).to have_http_status(:ok)
            expect(parsed_response['success']).to eq(true)
          end
        end

        context 'with non-workspace-local resource via custom lookup field (agents)' do
          # Agents are account-wide resources, NOT workspace-specific in MSP_LOCAL_DATA_SOURCES
          # Testing the else branch: when data_source is NOT in MSP_LOCAL_DATA_SOURCES,
          # no workspace conditions are added (early return at line 69)
          let(:account_agent) { add_test_agent(@account) }
          let!(:agent_lookup_field) do
            create_lookup_field(
              msp_client1.display_id,
              LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:agents].to_s,
              field_alias: 'test_agent_non_ws'
            )
          end

          before do
            @account.clear_ticket_fields_from_cache
            @account.reload
            msp_client1.make_current
          end

          it 'should succeed bulk update with agent lookup field since no workspace validation is applied' do
            # Since agents are NOT in MSP_LOCAL_DATA_SOURCES, the method returns early
            # and no workspace_id condition is added to the field options
            # This covers the else branch (early return) in msp_handle_custom_field_conditions
            field_name = agent_lookup_field.name.split("_#{@account.id}").first
            params = { ids: msp_display_ids, custom_fields: { "#{field_name}": account_agent.id } }

            put(:update_multiple, construct_params(params))

            expect(response).to have_http_status(:ok)
            expect(parsed_response['success']).to eq(true)
          end
        end
      end
    end
  end
end
