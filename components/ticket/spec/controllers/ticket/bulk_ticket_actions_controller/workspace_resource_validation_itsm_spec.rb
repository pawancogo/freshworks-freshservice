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

      context 'when account mode is ITSM' do
        let(:workspace1) { Workspace.primary_workspace }
        let(:ticket1) { create_ticket(workspace_id: workspace1.display_id) }
        let(:ticket2) { create_ticket(workspace_id: workspace1.display_id) }

        before do
          stub_private_api
          # The ITSM test account has no DepartmentForm record (department_forms is absent from
          # itsm_fixtures.yml), so custom_form returns nil and nil.fields raises NoMethodError.
          # Stub presence_of_required_fields to prevent the nil crash, and fields_initialize to
          # skip the FakeFormserv HTTP call that would otherwise run for any form-backed model.
          allow_any_instance_of(Has::Field::ValidationMethods).to receive(:presence_of_required_fields).and_return(true)
          allow_any_instance_of(ActsAs::Form::Methods).to receive(:fields_initialize).and_return(true)
          # Prevent the observer cascade (filter_observer_events → Admin::Observer::TicketWorker
          # runs inline → processes rules → may re-save tickets → further cascades).
          # Prevent dispatcher jobs on ticket create enqueuing inline workers.
          # These callbacks are irrelevant to workspace-resource validation correctness.
          allow_any_instance_of(Helpdesk::Ticket).to receive(:filter_observer_events)
          allow_any_instance_of(Helpdesk::Ticket).to receive(:pass_thro_biz_rules)
          create_ticket_field_mapping(@account.id, { workspace_id: workspace1.display_id })
        end

        after do
          stub_public_api
        end

        context 'with global department_id' do
          # In ITSM mode, departments are global and NOT associated with workspaces.
          # Use lazy `let` so each test only creates the department it actually references.
          let(:global_department1) { create_itil_department }
          let(:global_department2) { create_itil_department }

          it 'should succeed bulk update with department from any workspace since resources are global in ITSM' do
            display_ids = [ticket1.display_id, ticket2.display_id]
            # In ITSM, departments are global and can be used for any ticket regardless of workspace.
            # Validation happens before the worker enqueues, so inline! is not needed to verify
            # the HTTP outcome — the response reflects the validation result directly.
            params = { ids: display_ids, department_id: global_department1.id }

            put(:update_multiple, construct_params(params))

            expect(response).to have_http_status(:ok)
            expect(parsed_response['success']).to eq(true)
          end

          it 'should succeed bulk update with different global department' do
            display_ids = [ticket1.display_id]
            # Validation happens before the worker enqueues; response reflects validation directly.
            params = { ids: display_ids, department_id: global_department2.id }

            put(:update_multiple, construct_params(params))

            expect(response).to have_http_status(:ok)
            expect(parsed_response['success']).to eq(true)
          end
        end

        context 'with global location via custom lookup field' do
          # In ITSM mode, locations are global and NOT associated with workspaces.
          # Use lazy `let` so each test only creates the location it references.
          let(:global_location1) { create_location }
          let(:global_location2) { create_location }
          let!(:global_location_lookup_field) do
            create_lookup_field(
              Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
              LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:locations].to_s,
              field_alias: 'itsm_global_location'
            )
          end

          before do
            @account.clear_ticket_fields_from_cache
            @account.reload
            workspace1.make_current
            # The outer before already populated workspace1's full field mapping.
            # Only add the newly created global lookup field to workspace1's mapping
            # to avoid re-running the expensive ticket_default_workspace_populate.
            next_pos = Helpdesk::TicketFieldWsMapping.where(workspace_id: workspace1.display_id).maximum(:position).to_i + 1
            Helpdesk::TicketFieldWsMapping.find_or_create_by(
              field_id: global_location_lookup_field.id,
              workspace_id: workspace1.display_id
            ) { |m| m.position = next_pos }
          end

          it 'should succeed bulk update with any global location for tickets in workspace1' do
            display_ids = [ticket1.display_id, ticket2.display_id]
            field_name = global_location_lookup_field.name.split("_#{@account.id}").first
            # In ITSM, locations are global and can be used for any ticket
            params = { ids: display_ids, custom_fields: { "#{field_name}": global_location1.id } }

            # Response status is set by UpdateMultiple validation before the worker runs,
            # so Sidekiq::Testing.inline! is not needed to verify the HTTP outcome.
            put(:update_multiple, construct_params(params))

            expect(response).to have_http_status(:ok)
            expect(parsed_response['success']).to eq(true)
          end

          it 'should succeed bulk update with different global location for tickets in workspace1' do
            display_ids = [ticket2.display_id]
            field_name = global_location_lookup_field.name.split("_#{@account.id}").first
            # In ITSM, locations are global and can be used for any ticket
            params = { ids: display_ids, custom_fields: { "#{field_name}": global_location2.id } }

            # Response status is set by UpdateMultiple validation before the worker runs,
            # so Sidekiq::Testing.inline! is not needed to verify the HTTP outcome.
            put(:update_multiple, construct_params(params))

            expect(response).to have_http_status(:ok)
            expect(parsed_response['success']).to eq(true)
          end
        end

        context 'with global department via custom lookup field' do
          # In ITSM mode, departments are global and NOT associated with workspaces.
          # Use lazy `let` so each test only creates the department it references.
          let(:global_department1) { create_itil_department }
          let(:global_department2) { create_itil_department }
          let!(:global_department_lookup_field) do
            create_lookup_field(
              Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
              LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:departments].to_s,
              field_alias: 'itsm_global_dept'
            )
          end

          before do
            @account.clear_ticket_fields_from_cache
            @account.reload
            workspace1.make_current
            # The outer before already populated workspace1's full field mapping.
            # Only add the newly created global lookup field to workspace1's mapping
            # to avoid re-running the expensive ticket_default_workspace_populate.
            next_pos = Helpdesk::TicketFieldWsMapping.where(workspace_id: workspace1.display_id).maximum(:position).to_i + 1
            Helpdesk::TicketFieldWsMapping.find_or_create_by(
              field_id: global_department_lookup_field.id,
              workspace_id: workspace1.display_id
            ) { |m| m.position = next_pos }
          end

          it 'should succeed bulk update with any global department lookup for tickets in workspace1' do
            display_ids = [ticket1.display_id, ticket2.display_id]
            field_name = global_department_lookup_field.name.split("_#{@account.id}").first
            # In ITSM, departments are global and can be used for any ticket
            params = { ids: display_ids, custom_fields: { "#{field_name}": global_department1.id } }

            # Response status is set by UpdateMultiple validation before the worker runs,
            # so Sidekiq::Testing.inline! is not needed to verify the HTTP outcome.
            put(:update_multiple, construct_params(params))

            expect(response).to have_http_status(:ok)
            expect(parsed_response['success']).to eq(true)
          end

          it 'should succeed bulk update with any global department lookup for multiple tickets' do
            display_ids = [ticket1.display_id, ticket2.display_id]
            field_name = global_department_lookup_field.name.split("_#{@account.id}").first
            # In ITSM, departments are global and can be used for any ticket
            params = { ids: display_ids, custom_fields: { "#{field_name}": global_department2.id } }

            # Response status is set by UpdateMultiple validation before the worker runs,
            # so Sidekiq::Testing.inline! is not needed to verify the HTTP outcome.
            put(:update_multiple, construct_params(params))

            expect(response).to have_http_status(:ok)
            expect(parsed_response['success']).to eq(true)
          end
        end
      end
    end
  end
end
