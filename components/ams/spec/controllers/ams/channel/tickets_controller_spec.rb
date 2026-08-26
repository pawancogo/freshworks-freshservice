# frozen_string_literal: true

require_relative '../../../spec_helper'
require_relative '../../../support/matchers/have_enqueued_sidekiq_job_with_params'

module Ams
  module Channel
    RSpec.describe TicketsController, type: :controller, v2_controller: true do
      routes { Ams::Engine.routes }

      include ::Ticket::TicketsTestHelper
      include Ams::Ticket::TicketsTestHelper
      include JsonPattern
      include WorkspaceTestHelper
      include ChannelAuthHelper
      include Cmdb::CmdbTestHelper

      before do
        setup
        stub_private_api
        @account.features.alert_management.create
        Config.destroy_alert_management!
      end

      describe 'GET #show' do
        before(:each) do
          request.headers['Authorization'] = "Token #{JWT.encode({ iss: 'ams', exp: 2.days.from_now.to_i }, ::AuthHelper.get_service_secret('ams'))}"
        end
        let(:ticket) { create_ticket }
        let(:schema_less_ticket) { ticket.schema_less_ticket }

        it 'returns http status ok' do
          get :show, params: { id: ticket.display_id }, format: :json
          expect(response).to have_http_status(:ok)
          expect(parsed_response['ticket']['id']).to eq(ticket.display_id)
        end

        it 'returns http status ok when include params are present' do
          get :show, params: { id: ticket.display_id, include: 'stats' }, format: :json
          expect(response).to have_http_status(:ok)
          expect(parsed_response['ticket']['stats']).to be_present
        end

        it 'returns http status unprocessable_entity when include params are invalid' do
          get :show, params: { id: ticket.display_id, include: 'invalid' }, format: :json
          expect(response).to have_http_status(:unprocessable_entity)
          expect(parsed_response['errors']).to be_present
        end

        it 'returns http status ok when ticket is trashed' do
          allow(ticket).to receive(:archive_ticket?).and_return(false)

          get :show, params: { id: ticket.display_id }, format: :json
          expect(response).to have_http_status(:ok)
        end

        it 'returns http status record_not_found when ticket is trashed' do
          schema_less_ticket.trashed = true
          schema_less_ticket.save!(validate: false)
          allow(ticket).to receive(:archive_ticket?).and_return(true)
          allow(ticket).to receive(:schema_less_ticket).and_return(schema_less_ticket)
          get :show, params: { id: ticket.display_id }, format: :json
          expect(response).to have_http_status(:not_found)
        end

        it 'returns http status ok when ticket is not trashed' do
          schema_less_ticket.trashed = false
          schema_less_ticket.save!(validate: false)
          allow(ticket).to receive(:archive_ticket?).and_return(true)
          allow(ticket).to receive(:schema_less_ticket).and_return(schema_less_ticket)
          get :show, params: { id: ticket.display_id }, format: :json
          expect(response).to have_http_status(:ok)
        end
      end

      it("authentication success with all valid params responds success with description hash values") do
        post(:create, construct_params(:ticket => ticket_params_with_description_hash))
        parsed_response = JSON.parse(response.body)
        assert_response(201)
        expect(parsed_response["incident_ref_id"]).to_not(be_nil)
        expect(parsed_response["incident_id"]).to_not(be_nil)
      end
      it("authentication success with all valid params responds success and store sanitized values in notes") do
        params = ticket_params_with_description_hash
        params[:notes] = "<script>alert(0)</script><b>test</b>"
        post(:create, construct_params(:ticket => params))
        parsed_response = JSON.parse(response.body)
        assert_response(201)
        expect(parsed_response["incident_ref_id"]).to_not(be_nil)
        expect(parsed_response["incident_id"]).to_not(be_nil)
        ticket = @account.tickets.find_by(:display_id => parsed_response["incident_id"])
        expect(1).to(eq(ticket.notes.count))
        expect("<b>test</b>").to(eq(ticket.notes.first.body_html))
      end

      it("authentication success with all valid params responds success") do
        post(:create, construct_params(:ticket => ticket_params_with_description_hash))
        parsed_response = JSON.parse(response.body)
        assert_response(201)
        expect(parsed_response["incident_ref_id"]).to_not(be_nil)
        expect(parsed_response["incident_id"]).to_not(be_nil)
        expect(parsed_response['incident_human_display_id']).to be_present
      end

      it 'creates ticket with requester_id as system_user_id' do
        lparams = ticket_params_with_description_hash.tap { |p| p[:requester_id] = @account.system_user_from_cache.id }

        post :create, construct_params(ticket: lparams)
        parsed_response = JSON.parse(response.body)
        assert_response(201)
        expect(parsed_response['incident_id']).to_not(be_nil)
        expect(@account.tickets.find_by(display_id: parsed_response['incident_id']).requester_id).to eq(@account.system_user_from_cache.id)
      end

      it 'authentication success with all valid params raise forbidden request if workspace is not incident enabled' do
        allow_any_instance_of(Workspace).to(receive(:incident_enabled?).and_return(false))
        post(:create, construct_params(ticket: ticket_params_with_description_hash))
        assert_response(:forbidden)
        parsed_response = JSON.parse(response.body)
        expect('Workspace is not incident enabled.').to(eq(parsed_response['errors']))
      end

      it('authentication success with all valid params') do
        begin
          workspace = Workspace.primary_workspace
          ticket_params = ticket_params_with_description_hash
          ticket_params[:workspace_id] = workspace.display_id
          post(:create, construct_params(:ticket => ticket_params))
          assert_response(201)
          expect(parsed_response['incident_ref_id']).to_not(be_nil)
          expect(parsed_response['incident_id']).to_not(be_nil)
        ensure

        end
      end

      describe 'Create Major Incident cases' do
        before(:each) do
          Workspace.reset_current
          @account.workspaces.create(name: Faker::Lorem.characters(number: 5), account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:facilities], primary: 1).make_current
          allow_any_instance_of(Workspace).to(receive(:incident_enabled?).and_return(true))
          allow_any_instance_of(Workspace).to(receive(:major_incident_enabled?).and_return(true))
          @ticket_params = ticket_params_with_description_hash
          @ticket_params[:workspace_id] = Workspace.current.display_id
          @ticket_params[:ticket_type] = Ams::Constants::TICKET_TYPE[:major_incident]
        end

        describe 'when major_incident feature is added and' do
          before(:each) do
            allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
            Account.current.features.major_incident.create
          end

          context 'when ams is impacted' do
            it 'creates major incident' do
              post(:create, construct_params(ticket: @ticket_params))
              parsed_response = JSON.parse(response.body)
              expect(parsed_response['incident_id']).to_not(be_nil)
              ticket = Account.current.tickets.find_by(display_id: parsed_response['incident_id'])
              expect(ticket).to be_present
              expect(ticket.ticket_type).to eq(TicketConstants::MAJOR_INCIDENT)
            end
          end

          context 'when workspace has ticket_type: major_incident enabled' do
            it 'creates major incident' do
              allow_any_instance_of(Workspace).to(receive(:major_incident_enabled?).and_return(true))
              post(:create, construct_params(ticket: @ticket_params))
              parsed_response = JSON.parse(response.body)
              expect(parsed_response['incident_id']).to_not(be_nil)
              ticket = Account.current.tickets.find_by(display_id: parsed_response['incident_id'])
              expect(ticket).to be_present
              expect(ticket.ticket_type).to eq(TicketConstants::MAJOR_INCIDENT)
            end
          end

          context 'when workspace has ticket_type: major_incident disabled' do
            it 'does not create major incident and throws error' do
              allow_any_instance_of(Workspace).to(receive(:major_incident_enabled?).and_return(false))
              post(:create, construct_params(ticket: @ticket_params))
              parsed_response = JSON.parse(response.body)
              expect('Workspace is not major incident enabled.').to eq(parsed_response['errors'])
            end
          end
        end

        describe 'when major_incident feature is removed and' do
          before(:each) do
            Account.current.features.major_incident.destroy
          end

          context 'when ams is impacted' do
            it 'creates major incident' do
              post(:create, construct_params(ticket: @ticket_params))
              parsed_response = JSON.parse(response.body)
              expect('Account does not have major incident feature').to eq(parsed_response['errors'])
            end
          end
        end
      end

      it("authentication success with mandatory department default field responds success") do
        @account.ticket_fields.find_by(:name => :department).update(:required => true)
        post(:create, construct_params(:ticket => ticket_params_with_description_hash))
        parsed_response = JSON.parse(response.body)
        assert_response(201)
        expect(parsed_response["incident_ref_id"]).to_not(be_nil)
        expect(parsed_response["incident_id"]).to_not(be_nil)
      end
      it("authentication success with mandatory custom field responds success") do
        create_mandatory_custom_field
        @account.ticket_fields.reload
        post(:create, construct_params(:ticket => ticket_params_with_description_hash))
        parsed_response = JSON.parse(response.body)
        assert_response(201)
        expect(parsed_response["incident_ref_id"]).to_not(be_nil)
        expect(parsed_response["incident_id"]).to_not(be_nil)
      end
      it("with valid params updates successfully") do
        ticket = create_ticket(:status => ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key("Open"), :priority => TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low])
        attributes = { :status => ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key("Resolved"), :priority => TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent] }
        put(:update, construct_params(:id => ticket.display_id, :ticket => attributes))
        assert_response(200)
        ticket.reload
        expect(::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key("Resolved")).to(eq(ticket.status))
        expect(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]).to(eq(ticket.priority))
      end
      it("with valid params updates priority if it is lower and status is present") do
        ticket = create_ticket(:status => ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key("Open"), :priority => TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low])
        attributes = { :status => ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key("Resolved"), :priority => TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent] }
        ticket.update_column(:priority, TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high])
        attributes[:priority] = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low]
        put(:update, construct_params(:id => ticket.display_id, :ticket => attributes))
        assert_response(200)
        ticket.reload
        expect(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low]).to(eq(ticket.priority))
      end
      it("with valid params does not update priority if it is lower and status is not present") do
        ticket = create_ticket(:status => ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key("Open"), :priority => TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low])
        attributes = { :status => ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key("Resolved"), :priority => TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent] }
        ticket.update_column(:priority, TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high])
        attributes[:priority] = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low]
        put(:update, construct_params(:id => ticket.display_id, :ticket => attributes.slice(:priority)))
        assert_response(200)
        ticket.reload
        expect(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]).to(eq(ticket.priority))
      end
      it("with valid params should not open ticket when status is not passed") do
        ticket = create_ticket(:status => ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key("Open"), :priority => TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low])
        attributes = { :status => ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key("Resolved"), :priority => TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent] }
        ticket.update(:status => ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key("Resolved"))
        put(:update, construct_params(:id => ticket.display_id, :ticket => attributes.slice(:priority)))
        assert_response(200)
        ticket.reload
        expect(::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key("Resolved")).to(eq(ticket.status))
        expect(attributes[:priority]).to(eq(ticket.priority))
      end
      it('with valid params enqueues ticket asset sync service with asset params') do
        ticket = create_ticket(status: ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key('Open'), priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low])
        asset = create_config_item({ ci_type_id: Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:services]).id })
        attributes = { status: ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key('Resolved'), priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent] }
        asset_hash = { id: asset.display_id, detach: true }
        expect do
          put(:update, construct_params(id: ticket.display_id, ticket: attributes.merge!(assets: asset_hash)))
          assert_response(200)
        end.to change { Sidekiq::Worker.jobs.size }
        expect(Sidekiq::Worker.jobs).to have_enqueued_sidekiq_job_with_params('Ams::IncidentAssetAssociationWorker',
                                                                              { 'ticket_id' => ticket.id, 'assets' => { 'id' => asset_hash[:id], 'detach' => true }, 'current_user_id' => User.current.id })
      end

      it('with valid params enqueues ticket asset sync service with asset params') do
        ticket = create_ticket(status: ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key('Open'), priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low])
        asset = create_config_item_list_without_call_back(1, { ci_type_id: @account.ci_types.services, roots_ref_id: Cmdb::CmdbConstants::CI_TYPES[:services], requester_id: @agent.id })[0]
        attributes = { status: ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key('Resolved'), priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent] }
        asset_hash = { id: asset.display_id }
        Sidekiq::Testing.inline! do
          put(:update, construct_params(id: ticket.display_id, ticket: attributes.merge!(assets: asset_hash)))
          assert_response(200)
        end
        expect(ticket.cmdb_impacted_services.count).to be(1)
      end

      it('with valid params doesnt enqueues ticket asset sync service with asset params') do
        ticket = create_ticket(status: ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key('Open'), priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low])
        attributes = { status: ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key('Resolved'), priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent] }
        asset_hash = { detach: true }
        expect do
          put(:update, construct_params(id: ticket.display_id, ticket: attributes.merge!(assets: asset_hash)))
          assert_response(200)
        end.to change { Sidekiq::Worker.jobs.size }
        expect(Sidekiq::Worker.jobs).not_to have_enqueued_sidekiq_job_with_params('Ams::IncidentAssetAssociationWorker',
                                                                                  { 'ticket_id' => ticket.id, 'assets' => { 'detach' => true }, 'current_user_id' => User.current.id })
      end
      it("with additional params updates successfully") do
        ticket = create_ticket(:status => ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key("Open"), :priority => TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low])
        attributes = { :status => ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key("Resolved"), :priority => TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent] }
        put(:update, construct_params(:id => ticket.display_id, :ticket => ticket_params_with_description_hash.merge!(attributes)))
        assert_response(200)
        ticket.reload
        expect(::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key("Resolved")).to(eq(ticket.status))
        expect(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]).to(eq(ticket.priority))
      end
      it("with not existing id params updates successfully") do
        attributes = { :status => ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key("Resolved"), :priority => TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent] }
        put(:update, construct_params(:id => "not_existing_id", :ticket => attributes))
        assert_response(404)
        parsed_response = JSON.parse(response.body)
        expect(parsed_response["message"]).to_not(be_nil)
      end

      describe 'Status validation tests' do
        let(:ticket) { create_ticket(status: ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key('Open'), priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low]) }

        # Helper method to create real status objects for mocking
        def create_status_mock(status_id:, deleted: false, name: 'Test Status', customer_display_name: 'Test Display')
          Helpdesk::TicketStatus.new(
            account_id: Account.current.id,
            status_id: status_id,
            deleted: deleted,
            name: name,
            customer_display_name: customer_display_name,
            position: 1
          )
        end

        context 'with valid status' do
          it 'updates successfully with valid status from account ticket_status_values_from_cache' do
            valid_status_id = 2
            status_mock = create_status_mock(
              status_id: valid_status_id,
              deleted: false,
              name: 'Open',
              customer_display_name: 'Being Processed'
            )
            allow_any_instance_of(Account).to receive(:ticket_status_values_from_cache).and_return([status_mock])

            attributes = { status: valid_status_id, priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent] }
            put(:update, construct_params(id: ticket.display_id, ticket: attributes))

            expect(response.status).to eq(200)
            ticket.reload
            expect(ticket.status).to eq(valid_status_id)
          end

          it 'updates successfully with string status when allow_string_param is true' do
            valid_status_id = 3
            status_mock = create_status_mock(
              status_id: valid_status_id,
              deleted: false,
              name: 'Pending',
              customer_display_name: 'Awaiting your Reply'
            )
            allow_any_instance_of(Account).to receive(:ticket_status_values_from_cache).and_return([status_mock])

            attributes = { status: valid_status_id.to_s, priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent] }
            put(:update, construct_params(id: ticket.display_id, ticket: attributes))

            expect(response.status).to eq(200)
            ticket.reload
            expect(ticket.status).to eq(valid_status_id)
          end
        end

        context 'with invalid status' do
          it 'fails validation with status not in account ticket_status_values_from_cache' do
            # Mock valid status values that don't include the status we're trying to set
            valid_status_mock = create_status_mock(status_id: 2, deleted: false, name: 'Open', customer_display_name: 'Being Processed')
            allow_any_instance_of(Account).to receive(:ticket_status_values_from_cache).and_return([valid_status_mock])

            invalid_status_id = 999
            attributes = { status: invalid_status_id, priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent] }
            put(:update, construct_params(id: ticket.display_id, ticket: attributes))

            expect(response.status).to eq(422)
            parsed_response = JSON.parse(response.body)
            expect(parsed_response['errors']).to be_present
          end

          it 'fails validation with deleted status' do
            # Mock status values where the status is marked as deleted
            deleted_status_id = 4
            deleted_status_mock = create_status_mock(status_id: deleted_status_id, deleted: true, name: 'Resolved', customer_display_name: 'This ticket has been Resolved')
            valid_status_mock = create_status_mock(status_id: 2, deleted: false, name: 'Open', customer_display_name: 'Being Processed')
            allow_any_instance_of(Account).to receive(:ticket_status_values_from_cache).and_return([deleted_status_mock, valid_status_mock])

            attributes = { status: deleted_status_id, priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent] }
            put(:update, construct_params(id: ticket.display_id, ticket: attributes))

            expect(response.status).to eq(422)
            parsed_response = JSON.parse(response.body)
            expect(parsed_response['errors']).to be_present
          end

          it 'fails validation with nil status' do
            attributes = { status: nil, priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent] }
            put(:update, construct_params(id: ticket.display_id, ticket: attributes))

            expect(response.status).to eq(422)
            parsed_response = JSON.parse(response.body)
            expect(parsed_response['errors']).to be_present
          end

          it 'fails validation with non-integer status' do
            # Mock valid status values using OpenStruct
            valid_status_mock = create_status_mock(status_id: 2, deleted: false, name: 'Open', customer_display_name: 'Being Processed')
            allow_any_instance_of(Account).to receive(:ticket_status_values_from_cache).and_return([valid_status_mock])

            attributes = { status: 'invalid_status', priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent] }
            put(:update, construct_params(id: ticket.display_id, ticket: attributes))

            expect(response.status).to eq(422)
            parsed_response = JSON.parse(response.body)
            expect(parsed_response['errors']).to be_present
          end
        end

        context 'with multiple status values' do
          it 'updates successfully when status is in list of valid non-deleted statuses' do
            # Mock multiple status values with mix of deleted and non-deleted using OpenStruct
            valid_status_id = 3
            valid_status_mock = create_status_mock(status_id: valid_status_id, deleted: false, name: 'Pending', customer_display_name: 'Awaiting your Reply')
            deleted_status_mock = create_status_mock(status_id: 5, deleted: true, name: 'Closed', customer_display_name: 'This ticket has been Closed')
            another_valid_status_mock = create_status_mock(status_id: 6, deleted: false, name: 'Custom Status', customer_display_name: 'Custom Status Display')

            allow_any_instance_of(Account).to receive(:ticket_status_values_from_cache)
                                                .and_return([valid_status_mock, deleted_status_mock, another_valid_status_mock])

            attributes = { status: valid_status_id, priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent] }
            put(:update, construct_params(id: ticket.display_id, ticket: attributes))

            expect(response.status).to eq(200)
            ticket.reload
            expect(ticket.status).to eq(valid_status_id)
          end
        end

        context 'with custom statuses' do
          it 'updates successfully with custom status from account cache' do
            # Mock custom status values that might be account-specific
            custom_status_id = 100 # Custom status ID outside default range
            custom_status_mock = create_status_mock(status_id: custom_status_id, deleted: false, name: 'Custom Status', customer_display_name: 'Custom Status Display')
            default_status_mock = create_status_mock(status_id: 2, deleted: false, name: 'Open', customer_display_name: 'Being Processed')

            allow_any_instance_of(Account).to receive(:ticket_status_values_from_cache)
                                                .and_return([custom_status_mock, default_status_mock])

            attributes = { status: custom_status_id, priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent] }
            put(:update, construct_params(id: ticket.display_id, ticket: attributes))

            expect(response.status).to eq(200)
            ticket.reload
            expect(ticket.status).to eq(custom_status_id)
          end

          it 'fails validation with custom status not in account cache' do
            # Mock account cache with only default statuses, no custom ones
            default_status_mock = create_status_mock(status_id: 2, deleted: false, name: 'Open', customer_display_name: 'Being Processed')
            another_default_status_mock = create_status_mock(status_id: 3, deleted: false, name: 'Pending', customer_display_name: 'Awaiting your Reply')

            allow_any_instance_of(Account).to receive(:ticket_status_values_from_cache)
                                                .and_return([default_status_mock, another_default_status_mock])

            # Try to update with a custom status ID not in the account's cache
            custom_status_id = 150
            attributes = { status: custom_status_id, priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent] }
            put(:update, construct_params(id: ticket.display_id, ticket: attributes))

            expect(response.status).to eq(422)
            parsed_response = JSON.parse(response.body)
            expect(parsed_response['errors']).to be_present
          end

          it 'fails validation with deleted custom status' do
            # Mock custom status that is marked as deleted
            deleted_custom_status_id = 200
            deleted_custom_status_mock = create_status_mock(status_id: deleted_custom_status_id, deleted: true, name: 'Deleted Custom', customer_display_name: 'Deleted Custom Display')
            active_custom_status_mock = create_status_mock(status_id: 201, deleted: false, name: 'Active Custom', customer_display_name: 'Active Custom Display')
            default_status_mock = create_status_mock(status_id: 2, deleted: false, name: 'Open', customer_display_name: 'Being Processed')

            allow_any_instance_of(Account).to receive(:ticket_status_values_from_cache)
                                                .and_return([deleted_custom_status_mock, active_custom_status_mock, default_status_mock])

            attributes = { status: deleted_custom_status_id, priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent] }
            put(:update, construct_params(id: ticket.display_id, ticket: attributes))

            expect(response.status).to eq(422)
            parsed_response = JSON.parse(response.body)
            expect(parsed_response['errors']).to be_present
          end

          it 'updates successfully with mix of default and custom statuses in cache' do
            # Mock scenario with both default and custom statuses
            default_status_id = 2
            custom_status_id = 300
            another_custom_status_id = 301

            default_status_mock = create_status_mock(status_id: default_status_id, deleted: false, name: 'Open', customer_display_name: 'Being Processed')
            custom_status_mock = create_status_mock(status_id: custom_status_id, deleted: false, name: 'Custom Status 1', customer_display_name: 'Custom Status 1 Display')
            another_custom_status_mock = create_status_mock(status_id: another_custom_status_id, deleted: false, name: 'Custom Status 2', customer_display_name: 'Custom Status 2 Display')
            deleted_custom_status_mock = create_status_mock(status_id: 302, deleted: true, name: 'Deleted Custom', customer_display_name: 'Deleted Custom Display')

            allow_any_instance_of(Account).to receive(:ticket_status_values_from_cache)
                                                .and_return([default_status_mock, custom_status_mock, another_custom_status_mock, deleted_custom_status_mock])

            # Test updating with custom status
            attributes = { status: custom_status_id, priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent] }
            put(:update, construct_params(id: ticket.display_id, ticket: attributes))

            expect(response.status).to eq(200)
            ticket.reload
            expect(ticket.status).to eq(custom_status_id)
          end

          it 'validates custom status IDs with string conversion' do
            # Mock custom status with string-to-integer conversion
            custom_status_id = 400
            custom_status_mock = create_status_mock(status_id: custom_status_id, deleted: false, name: 'String Custom', customer_display_name: 'String Custom Display')

            allow_any_instance_of(Account).to receive(:ticket_status_values_from_cache)
                                                .and_return([custom_status_mock])

            # Pass custom status as string
            attributes = { status: custom_status_id.to_s, priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent] }
            put(:update, construct_params(id: ticket.display_id, ticket: attributes))

            expect(response.status).to eq(200)
            ticket.reload
            expect(ticket.status).to eq(custom_status_id)
          end

          it 'handles edge case with very high custom status IDs' do
            # Mock custom status with high ID (edge case)
            high_custom_status_id = 999999
            high_custom_status_mock = create_status_mock(status_id: high_custom_status_id, deleted: false, name: 'High ID Custom', customer_display_name: 'High ID Custom Display')

            allow_any_instance_of(Account).to receive(:ticket_status_values_from_cache)
                                                .and_return([high_custom_status_mock])

            attributes = { status: high_custom_status_id, priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent] }
            put(:update, construct_params(id: ticket.display_id, ticket: attributes))

            expect(response.status).to eq(200)
            ticket.reload
            expect(ticket.status).to eq(high_custom_status_id)
          end
        end
      end

      describe 'Update Major Incident cases' do
        before do
          allow_any_instance_of(Workspace).to receive(:priority_matrix_values_from_cache).and_return(Account.current.priority_matrix_values_from_cache)
          @account.workspaces.create(name: Faker::Lorem.characters(number: 5), account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:facilities], primary: 1)
          @account.workspaces.create(name: Faker::Lorem.characters(number: 5), account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:global], primary: 0)
          allow_any_instance_of(Helpdesk::Ticket).to(receive(:update_dueby)).and_return(true)
          allow_any_instance_of(Helpdesk::Ticket).to(receive(:change_resolution_time_by_bhrs)).and_return(true)
        end

        let(:ticket_attributes) { { status: ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key('Resolved'), priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent] } }
        let(:test_mi) do
          Current::MajorIncident.mim_event!
          create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT, workspace_id: Workspace.current.display_id)
        end
        let(:test_inc) { create_ticket(status: ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key('Open'), priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low], workspace_id: Workspace.current.display_id) }

        context 'with Major Incident feature present' do
          before(:each) do
            allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
            Account.current.features.major_incident.create
          end

          context 'with ams is impacted' do
            # Major Incident update is not applicable for legacy ams accounts without alert_automator & alert_rule_migration flag
            it 'throws error and does not update the incident' do
              allow_any_instance_of(Account).to(receive(:alert_automator?).and_return(false))
              allow_any_instance_of(Account).to(receive(:alert_rules_migration?).and_return(false))
              put(:update, construct_params(id: test_mi.display_id, ticket: ticket_attributes, meta: workflow_meta))
              expect(response.status).to eq(403)
              parsed_response = JSON.parse(response.body)
              expect('Cannot update for Major Incident').to eq(parsed_response['errors'])
            end

            # Major Incident update is not applicable for alert rules migration accounts with only alert_rule_migration flag
            it 'throws error and does not update the incident' do
              allow_any_instance_of(Account).to(receive(:alert_automator?).and_return(false))
              allow_any_instance_of(Account).to(receive(:alert_rules_migration?).and_return(true))
              put(:update, construct_params(id: test_mi.display_id, ticket: ticket_attributes, meta: workflow_meta))
              expect(response.status).to eq(403)
              parsed_response = JSON.parse(response.body)
              expect('Cannot update for Major Incident').to eq(parsed_response['errors'])
            end

            # Major Incident update is applicable for newly onboarded ams accounts with alert automator flag and without alert_rule_migration flag
            it 'updates the incident without alert_rule_migration flag' do
              allow_any_instance_of(Account).to(receive(:alert_automator?).and_return(true))
              allow_any_instance_of(Account).to(receive(:alert_rules_migration?).and_return(false))
              put(:update, construct_params(id: test_mi.display_id, ticket: ticket_attributes, meta: workflow_meta))
              expect(response.status).to eq(200)
            end

            # Major Incident update is applicable for newly onboarded ams accounts with alert automator flag and with alert_rule_migration flag
            it 'updates the incident with alert_rule_migration flag' do
              allow_any_instance_of(Account).to(receive(:alert_automator?).and_return(true))
              allow_any_instance_of(Account).to(receive(:alert_rules_migration?).and_return(true))
              put(:update, construct_params(id: test_mi.display_id, ticket: ticket_attributes, meta: workflow_meta))
              expect(response.status).to eq(200)
            end
          end
        end

        context 'with Major Incident feature removed' do
          context 'for update of normal incident' do
            it 'should not updates the incident successfully' do
              Account.current.features.major_incident.destroy
              put(:update, construct_params(id: test_inc.display_id, ticket: ticket_attributes, meta: workflow_meta))
              expect(response.status).to eq(200)
            end
          end
        end
      end

      describe 'PUT #update tag' do
        before(:each) do
          request.headers['Authorization'] = "Token #{JWT.encode({ iss: 'ams', exp: 2.days.from_now.to_i }, ::AuthHelper.get_service_secret('ams'))}"
          allow_any_instance_of(Account).to receive(:alert_automator?).and_return(true)
        end

        let(:ticket) { create_ticket }

        context 'when update is successful' do
          it 'returns http status ok with valid params' do
            attributes = {
              status: ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key('Resolved'),
              priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]
            }

            put :update, construct_params(id: ticket.display_id, ticket: attributes)

            expect(response).to have_http_status(:ok)
            ticket.reload
            expect(ticket.status).to eq(::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key('Resolved'))
            expect(ticket.priority).to eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent])
          end

          it 'returns http status ok with valid tags' do
            attributes = {
              status: ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key('Resolved'),
              tags: %w[valid_tag_1 valid_tag_2]
            }

            put :update, construct_params(id: ticket.display_id, ticket: attributes)

            expect(response).to have_http_status(:ok)
          end

          it 'filters out empty tags and processes successfully' do
            meta = {
              workflow: {
                id: Faker::Number.number(digits: 3),
                name: Faker::Lorem.word,
                workspace_id: Faker::Number.number(digits: 1),
                properties: {
                  current_event_name: 'Alert is updated'
                },
                changes: [
                  {
                    'name' => 'add_tag',
                    'values' => ''
                  },
                  {
                    'name' => 'add_tag',
                    'values' => '  '
                  },
                  {
                    'name' => 'add_tag',
                    'values' => 'valid_tag'
                  },
                  {
                    'name' => 'add_tag',
                    'values' => 'another_tag'
                  }
                ]
              }
            }

            attributes = {
              status: ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key('Resolved'),
              tags: ['', 'valid_tag', '   ', 'another_tag']
            }

            put :update, construct_params(id: ticket.display_id, ticket: attributes, meta: meta)

            expect(response).to have_http_status(:ok)
            ticket.reload
            tag_names = ticket.tags.map(&:name)
            expect(tag_names).to include('valid_tag', 'another_tag')
            expect(tag_names).not_to include('', '   ')
          end

          it 'processes workflow meta with empty tag values successfully' do
            attributes = {
              status: ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key('Resolved'),
              tags: ['']
            }
            meta_params = {
              workflow: {
                id: 25000076797,
                name: 'Check MK Alerts v2',
                workspace_id: 2,
                properties: { current_event_name: 'Web Request Response' },
                changes: [
                  {
                    name: 'add_tag',
                    values: [''],
                    private: true
                  }
                ]
              }
            }

            put :update, construct_params(id: ticket.display_id, ticket: attributes, meta: meta_params)

            expect(response).to have_http_status(:ok)
          end

          it 'handles comma-separated string tags correctly' do
            attributes = {
              status: ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key('Resolved'),
              tags: 'tag1,tag2, tag3 ,  tag4  '  # String with commas and extra spaces
            }

            put :update, construct_params(id: ticket.display_id, ticket: attributes)

            expect(response).to have_http_status(:ok)
            ticket.reload
            tag_names = ticket.tags.map(&:name)
            expect(tag_names).to include('tag1', 'tag2', 'tag3', 'tag4')
            expect(tag_names.length).to eq(4)
          end

          it 'handles comma-separated string with empty values' do
            attributes = {
              status: ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key('Resolved'),
              tags: 'valid_tag1,,valid_tag2,   ,valid_tag3'  # String with empty values between commas
            }

            put :update, construct_params(id: ticket.display_id, ticket: attributes)

            expect(response).to have_http_status(:ok)
            ticket.reload
            tag_names = ticket.tags.map(&:name)
            expect(tag_names).to include('valid_tag1', 'valid_tag2', 'valid_tag3')
            expect(tag_names).not_to include('', '   ')
            expect(tag_names.length).to eq(3)
          end

          it 'handles single tag as string without commas' do
            attributes = {
              status: ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key('Resolved'),
              tags: 'single_tag'  # Single string tag
            }

            put :update, construct_params(id: ticket.display_id, ticket: attributes)

            expect(response).to have_http_status(:ok)
            ticket.reload
            tag_names = ticket.tags.map(&:name)
            expect(tag_names).to include('single_tag')
            expect(tag_names.length).to eq(1)
          end

          it 'handles empty string tags parameter' do
            attributes = {
              status: ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key('Resolved'),
              tags: ''  # Empty string
            }

            put :update, construct_params(id: ticket.display_id, ticket: attributes)

            expect(response).to have_http_status(:ok)
            # No tags should be added when empty string is provided
          end

          it 'handles string with only commas and spaces' do
            attributes = {
              status: ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key('Resolved'),
              tags: ' , , ,   '  # Only commas and spaces
            }

            put :update, construct_params(id: ticket.display_id, ticket: attributes)

            expect(response).to have_http_status(:ok)
            ticket.reload
            tag_names = ticket.tags.map(&:name)
            expect(tag_names).to be_empty
          end
        end

        context 'when validation errors occur' do
          it 'returns http status unprocessable_entity for parameter validation errors' do
            ticket = create_ticket(
              status: ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key('Open'),
              priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low]
            )

            # These will be caught by validate_params before_action
            attributes = {
              priority: 999,  # Invalid priority
              status: 999,    # Invalid status
              tags: ['valid_tag']
            }

            put :update, construct_params(id: ticket.display_id, ticket: attributes)

            expect(response).to have_http_status(:unprocessable_entity)

            # Check the structured error format from validate_params
            expect(parsed_response).to have_key('description')
            expect(parsed_response).to have_key('errors')
            expect(parsed_response['description']).to eq('Validation failed')

            errors = parsed_response['errors']
            expect(errors).to be_an(Array)

            # Check priority error
            priority_error = errors.find { |e| e['field'] == 'priority' }
            expect(priority_error).to be_present
            expect(priority_error['message']).to include('It should be one of these values')
            expect(priority_error['code']).to eq('invalid_value')

            # Check status error
            status_error = errors.find { |e| e['field'] == 'status' }
            expect(status_error).to be_present
            expect(status_error['message']).to include('It should be one of these values')
            expect(status_error['code']).to eq('invalid_value')
          end

          it 'returns http status unprocessable_entity for model validation errors' do
            ticket = create_ticket(
              status: ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key('Open'),
              priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low]
            )

            # Mock save_ticket to add model validation errors
            allow_any_instance_of(Helpdesk::Ticket).to receive(:save_ticket) do |ticket_instance|
              ticket_instance.errors.add(:tags, 'Tag name can\'t be blank')
              ticket_instance.errors.add(:base, 'Some other validation error')
              false
            end

            attributes = {
              status: ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key('Resolved'),
              tags: ['invalid_tag']
            }

            put :update, construct_params(id: ticket.display_id, ticket: attributes)

            expect(response).to have_http_status(:unprocessable_entity)

            # Model validation errors use render_errors_with_status which has different format
            # The format depends on the /response template - it might be simpler
            expect(parsed_response['tags']).present?
            expect(parsed_response['tags']).to include('Tag name can\'t be blank')
            expect(parsed_response['base']).present?
            expect(parsed_response['base']).to include('Some other validation error')
          end
        end

        private

        # Helper method to create a mock tag object without using OpenStruct or double
        def create_tag_mock(name: 'test_tag', account_id: nil)
          tag = Helpdesk::Tag.new(
            name: name,
            account_id: account_id || Account.current.id,
            tag_uses_count: 0
          )
          # Don't save to avoid actual database operations in mocks
          tag.define_singleton_method(:persisted?) { true }
          tag.define_singleton_method(:id) { rand(1000..9999) }
          tag
        end

        # Helper method to create an invalid tag mock that will cause validation errors
        def create_invalid_tag_mock
          tag = Helpdesk::Tag.new(
            name: 'Invalid',
            account_id: Account.current.id,
            tag_uses_count: 0
          )
          tag.define_singleton_method(:valid?) { false }
          tag.define_singleton_method(:persisted?) { false }

          # Add validation errors
          tag.errors.add(:name, 'can\'t be blank')
          tag.errors.add(:name, 'is too short (minimum is 1 character)')

          tag
        end

        # Helper method to create a tag that would violate unique constraints
        def create_duplicate_tag_mock(name: 'duplicate_tag')
          tag = create_tag_mock(name: name)
          tag.define_singleton_method(:save) do
            errors.add(:name, 'has already been taken')
            false
          end
          tag.define_singleton_method(:save!) do
            raise ActiveRecord::RecordInvalid.new(self)
          end
          tag
        end
      end

      after do
        stub_public_api
      end

      private

      def create_mandatory_custom_field
        @account.ticket_fields_with_nested_fields.custom_fields.each do |custom_field|
          custom_field.destroy
        end
        field_name = SafeCustomFieldLabel.generate
        flexifield_def_id = @account.flexi_field_defs.find_by(:name => ("Ticket_#{@account.id}")).id
        flexifield_def_entry = FactoryBot.create(:flexifield_def_entry, flexifield_def_id: flexifield_def_id, flexifield_alias: ("#{field_name}_#{@account.id}"), flexifield_name: 'ffs_01', account_id: @account.id)
        FactoryBot.create(:ticket_field, account_id: @account.id, name: ("#{field_name}_#{@account.id}"), label: field_name, label_in_portal: field_name, required: true, flexifield_def_entry_id: flexifield_def_entry.id)
        @account.clear_ticket_fields_from_cache
        @account.reload
      end

      def workflow_meta
        {
          workflow: {
            id: Faker::Number.number(digits: 3),
            name: Faker::Lorem.word,
            workspace_id: Faker::Number.number(digits: 1),
            properties: {
              current_event_name: 'Alert is raised'
            },
            changes: [
              {
                'name' => 'priority',
                'values' => [TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent].to_s]
              },
              {
                'name' => 'status',
                'values' => [::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key('Resolved').to_s]
              }
            ]
          }
        }
      end
    end
  end
end
