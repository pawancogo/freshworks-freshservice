# frozen_string_literal: true

require_relative '../../spec_helper'

module Ams
  RSpec.describe TicketsController, type: :controller, v2_controller: true do
    routes { Ams::Engine.routes }

    include ::Ticket::TicketsTestHelper
    include Ams::Ticket::TicketsTestHelper
    include WorkspaceHelper
    include ControllerTestHelper
    include Ams::AlertsHelper

    before { setup }
    after { @account.features.major_incident.destroy }

    before(:each) do
      allow_any_instance_of(Workspace).to receive(:priority_matrix_values_from_cache).and_return(Account.current.priority_matrix_values_from_cache)
      @workspace = @account.workspaces.create(name: Faker::Lorem.characters(number: 5), account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:facilities], primary: 1)
      allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
      @account.features.major_incident.create
    end

    let(:inc) { create_ticket(ticket_type: TicketConstants::INCIDENT, workspace_id: @workspace.display_id) }
    let(:major_inc) do
      Current::MajorIncident.mim_event!
      create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT, workspace_id: @workspace.display_id)
    end

    describe '#index' do
      let(:index_keys) { %w(id human_display_id) }

      context 'with valid params' do
        it 'gives list of tickets with necessary attributes' do
          get :index, controller_params(ids: [inc.display_id, major_inc.display_id].to_s)
          result = parsed_response['tickets']
          expect(result.count).to eq(2)
          expect(result.first.keys).to eq(index_keys)
        end
      end

      context 'with invalid params' do
        it 'throws invalid params error' do
          get :index, controller_params(ids: [Faker::Number.number(digits: 2)])
          expect(parsed_response['description']).to eq('Validation failed')
          expect(parsed_response['errors']).to eq([{'field' => 'errors', 'message' => 'Incorrect field format', 'code' => 'invalid_value' }])
        end
      end

      context 'with no params' do
        it 'throws invalid params error' do
          get :index, controller_params
          expect(parsed_response['description']).to eq('Validation failed')
          expect(parsed_response['errors']).to eq([ { 'field' => 'errors', 'message' => 'Invalid query params', 'code' => 'invalid_value' }])
        end
      end
    end

    describe '#alerts' do
      before do
        setup
        common_setup
      end

      def common_setup
        @alert = alert_index_data
      end

      let(:primary_ws) { Workspace.primary_workspace }
      let(:group) { create_group(@account, workspace_id: primary_ws.display_id) }
      let(:new_ws) { create_workspaces }
      let(:ticket) { create_ticket }
      let(:incident_id) { ticket.display_id }

      context 'when user has privileges' do
        it 'invokes ProxyService and renders the response' do
          allow_any_instance_of(Ams::ProxyService).to receive(:perform).and_return(@alert)
          test_role = create_role(privilege_list: %w[manage_tickets])
          current_user_login(test_role)
          get :alerts, controller_params(id: incident_id)
          expect(response).to have_http_status(:ok)
        end
      end

      context 'when user does not have privileges' do
        it 'will respond with 403 forbidden' do
          allow_any_instance_of(Ams::ProxyService).to receive(:perform).and_return(@alert)
          test_role = create_role(privilege_list: %w[view_ci])
          current_user_login(test_role)
          get :alerts, controller_params(id: incident_id)
          expect(response).to have_http_status(403)
        end
      end

      context 'when incident_id_index is present' do
        it 'updates the filter value for incident_id' do
          allow_any_instance_of(Ams::ProxyService).to receive(:perform).and_return(@alert)
          test_role = create_role(privilege_list: %w[manage_tickets])
          current_user_login(test_role)

          filter_with_incident = [{ 'condition' => 'incident_id', 'value' => [incident_id], 'operator' => 'is_in' }]
          get :alerts, controller_params(id: incident_id, filter: filter_with_incident.to_json)

          expect(response).to have_http_status(:ok)
        end

        it 'updates the filter value for incident_id but user doesnt have privileges' do
          allow_any_instance_of(Ams::ProxyService).to receive(:perform).and_return(@alert)
          test_role = create_role(privilege_list: %w[view_ci])
          current_user_login(test_role)

          filter_with_incident = [{ 'condition' => 'incident_id', 'value' => [incident_id], 'operator' => 'is_in' }]
          get :alerts, controller_params(id: incident_id, filter: filter_with_incident.to_json)

          expect(response).to have_http_status(:forbidden)
        end
      end

      context 'when user has privileges' do
        context 'when user is part of the group with manage_tickets privilege' do
          it 'should return 200 ok' do
            allow_any_instance_of(Ams::ProxyService).to receive(:perform).and_return(@alert)
            test_role = create_role(privilege_list: %w[manage_tickets])
            group = create_group(@account, workspace_id: Workspace.primary_workspace)
            ws_info = {
              workspace_info: [
                {
                  workspace_id: ticket.workspace.display_id,
                  observer_of: [],
                  member_of: [group.id],
                  roles: [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'], role_type: 2 }]
                }
              ]
            }
            user = add_test_esm_agent(@account, ws_info)
            login_as(user)

            get :alerts, controller_params(id: ticket.display_id)
            expect(response).to have_http_status(:ok)
          end
        end

        context 'when user is not part of the group with manage_tickets privilege' do
          it 'returns 403 Forbidden' do
            allow_any_instance_of(Ams::ProxyService).to receive(:perform).and_return(@alert)
            test_role = create_role(privilege_list: %w[manage_tickets])
            create_group(@account, workspace_id: Workspace.primary_workspace)

            ws_info = {
              workspace_info: [
                { workspace_id: Workspace.primary_workspace, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'], role_type: 2 }] }
              ]
            }
            user = add_test_esm_agent(@account, ws_info)
            login_as(user)

            get :alerts, controller_params(id: incident_id)
            expect(response).to have_http_status(:forbidden)
          end
        end
      end
    end

    describe '#create' do
      it('ticket') do
        allow_any_instance_of(Helpdesk::Ticket).to receive(:workspace).and_return(Workspace.primary_workspace)
        requester = add_new_user(@account)
        post(:create, construct_params(ticket_params(requester.id, rand((1..4)))))
        assert_response(200)
        expect(JSON.parse(response.body)['alert_ticket']['id']).to_not(be_nil)
        requester.destroy
      end

      it('ticket with valid categories') do
        allow_any_instance_of(Helpdesk::Ticket).to receive(:workspace).and_return(Workspace.primary_workspace)
        requester = add_new_user(@account)
        payload = ticket_params(requester.id, rand((1..4)))
        category = @account.shared_picklist_value_from_cache.first
        sub_category = category[:nested_options].first if category.present?
        item_category = sub_category[:nested_options].first if sub_category.present?
        payload.merge!(category: category[:value], sub_category: sub_category[:value], item_category: item_category[:value])
        post(:create, construct_params(payload))
        assert_response(200)
        new_ticket = @account.tickets.find(JSON.parse(response.body)['alert_ticket']['id'])
        expect(new_ticket).to_not(be_nil)
        expect(category[:value]).to(eq(new_ticket.category))
        expect(sub_category[:value]).to(eq(new_ticket.sub_category))
        expect(item_category[:value]).to(eq(new_ticket.item_category))
        requester.destroy
      end

      it('ticket with invalid categories') do
        allow_any_instance_of(Helpdesk::Ticket).to receive(:workspace).and_return(Workspace.primary_workspace)
        requester = add_new_user(@account)
        payload = ticket_params(requester.id, rand((1..4)))
        payload.merge!(category: Faker::Lorem.sentence, sub_category: Faker::Lorem.sentence, item_category: Faker::Lorem.sentence)
        post(:create, construct_params(payload))
        assert_response(200)
        new_ticket = @account.tickets.find(JSON.parse(response.body)['alert_ticket']['id'])
        expect(new_ticket).to_not(be_nil)
        expect(new_ticket.category).to(be_nil)
        expect(new_ticket.sub_category).to(be_nil)
        expect(new_ticket.item_category).to(be_nil)
        requester.destroy
      end

      it('invalid ticket') do
        allow_any_instance_of(Helpdesk::Ticket).to receive(:workspace).and_return(Workspace.primary_workspace)
        requester = add_new_user(@account)
        post(:create, construct_params(ticket_params(requester.id, rand((5..10)))))
        assert_response(422)
        expect(JSON.parse(response.body)['errors'].present?).to(eq(true))
      end

      describe '#ticket - major_incident create' do
        let(:test_user) { add_new_user(@account) }
        let(:payload) do
          ticket_params(test_user.id, rand((1..4))).tap do |hsh|
            hsh['ticket_type'] = Ams::Constants::TICKET_TYPE[:major_incident]
            hsh['workspace_id'] = Workspace.current.display_id
          end
        end

        context 'with major_incident feature' do
          before do
            @account.features.major_incident.create
            Workspace.primary_workspace.make_current
            allow_any_instance_of(described_class).to receive(:check_privilege).and_return(true)
            allow_any_instance_of(Helpdesk::Ticket).to receive(:workspace).and_return(Workspace.current)
          end
          context 'when user is having mi_create privilege' do
            before do
              test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:mi_create])
              agent = add_test_agent(@account, { user_roles_attributes: [{ role_id: test_role.id }] })
              login_as(agent)
            end

            it 'creates major incident as expected' do
              post(:create, construct_params(payload))
              expect(response.status).to eq(200)
              expect(parsed_response['alert_ticket']['id']).to be_present
            end
          end

          context 'when user is not having mi_create privilege' do
            before do
              test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:view_alerts])
              agent = add_test_agent(@account, { user_roles_attributes: [{ role_id: test_role.id }] })
              login_as(agent)
            end

            it 'throws forbidden error' do
              post(:create, construct_params(payload))
              expect(response.status).to eq(403)
              expect(parsed_response['errors'].first['code']).to eq('forbidden')
              expect(parsed_response['errors'].first['message']).to eq('Forbidden')
            end
          end
        end

        context 'without major_incident feature' do
          let(:primary_ws) { Workspace.primary_workspace }
          let(:group) { create_group(@account, workspace_id: primary_ws.display_id) }
          let(:new_ws) { create_workspaces({template_type: 1}) }
          before do
            test_role = create_role(privilege_list: %w[manage_alerts])
            current_user_login(test_role)
            @account.features.major_incident.destroy
          end
          it 'throws unprocessable_entity error' do
            post(:create, construct_params(payload))
            expect(response.status).to eq(422)
            expect(parsed_response['description']).to eq('Validation failed')
            expect(parsed_response['errors']).to eq([ { 'field' => 'error', 'message' => 'Major Incident not enabled', 'code' => 'unprocessable_entity' }])
          end
        end
      end
    end

    describe '#search' do
      let(:search_result_keys) { %w(id human_display_id ref_id subject created_at due_by requester_name) }
      context 'with no filter params' do
        it 'throws missing filter params error' do
          get :search, controller_params
          expect(parsed_response['description']).to eq('Validation failed')
          expect(parsed_response['errors'][0]).to eq({'field' => 'errors', 'message' => 'Missing filter params', 'code' => 'invalid_value'})
        end
      end

      context 'with no ticket_type in filter params' do
        it 'throws missing filter params error' do
          get :search, controller_params(filter: :invalid_value)
          expect(parsed_response['description']).to eq('Validation failed')
          expect(parsed_response['errors'][0]).to eq({'field' => 'ticket_type', 'message' => 'It should be of type String', 'code' => 'missing_field'})
        end
      end

      # ticket_type in filter cases - start
      context 'with invalid ticket_type filter' do
        it 'throws invalid ticket_type error' do
          get :search, controller_params(filter: "ticket_type: #{ Faker::Number.number(digits: 5) }")
          expect(parsed_response['description']).to eq('Validation failed')
          expect(parsed_response['errors'][0]).to eq({'field' => 'ticket_type', 'message' => 'It should be one of these values: \'1,8\'', 'code' => 'invalid_value'})
        end
      end

      context 'with incident ticket_type filter' do
        it 'gives the incidents list' do
          allow_any_instance_of(TicketSearchService).to(receive(:call).and_return(tickets_filter([inc.display_id])))
          get :search, controller_params(filter: "ticket_type: #{TicketConstants::ESM_TICKET_TYPES_BY_NAME[TicketConstants::INCIDENT]}")
          expect(parsed_response['tickets'].count).to eq(1)
          expect(parsed_response.dig('tickets', 0, 'ref_id')).to eq(inc.id)
          expect(parsed_response.dig('tickets', 0).keys).to eq(search_result_keys)
        end
      end

      context 'with major_incident ticket_type filter' do
        it 'gives the major incidents list' do
          allow_any_instance_of(TicketSearchService).to(receive(:call).and_return(tickets_filter([major_inc.display_id])))
          get :search, controller_params(filter: "ticket_type: #{TicketConstants::ESM_TICKET_TYPES_BY_NAME[TicketConstants::MAJOR_INCIDENT]}")
          expect(parsed_response['tickets'].count).to eq(1)
          expect(parsed_response.dig('tickets', 0, 'ref_id')).to eq(major_inc.id)
          expect(parsed_response.dig('tickets', 0).keys).to eq(search_result_keys)
        end
      end
      # ticket_type in filter cases - end

      # search_string in filter - start
      describe 'with search_string in filter params' do
        let(:ticket_type_filter) { "ticket_type: #{TicketConstants::ESM_TICKET_TYPES_BY_NAME[TicketConstants::INCIDENT]}" }

        context 'with less than 2 characters in search_string' do
          it 'throws min character expected error' do
            get :search, controller_params(filter: "#{ticket_type_filter} AND search_string: #{Faker::Lorem.characters(number: 1)}")
            expect(parsed_response['description']).to eq('Validation failed')
            expect(parsed_response['errors'][0]).to eq({'field' => 'search_string', 'message' => 'Has 1 characters, it should have minimum of 2 characters and can have maximum of 255 characters', 'code' => 'invalid_value'})
          end
        end

        context 'with more than 255 characters in search_string' do
          it 'throws max character allowed error' do
            get :search, controller_params(filter: "#{ticket_type_filter} AND search_string: #{Faker::Lorem.characters(number:  ApiConstants::MAX_LENGTH_STRING + 2)}")
            expect(parsed_response['description']).to eq('Validation failed')
            expect(parsed_response['errors'][0]).to eq({'field' => 'search_string', 'message' => 'Has 257 characters, it should have minimum of 2 characters and can have maximum of 255 characters', 'code' => 'invalid_value'})
          end
        end

        context 'with valid search_string' do
          it 'gives necessary ticket list' do
            allow_any_instance_of(TicketSearchService).to(receive(:call).and_return(tickets_filter([inc.display_id])))
            get :search, controller_params(filter: "#{ticket_type_filter} AND search_string: #{inc.subject}")
            expect(parsed_response['tickets'].count).to eq(1)
            expect(parsed_response.dig('tickets', 0, 'ref_id')).to eq(inc.id)
            expect(parsed_response.dig('tickets', 0).keys).to eq(search_result_keys)
          end
        end
      end
      # search_string in filter - end
    end

    def tickets_filter(ids)
      Account.current.tickets.where(display_id: ids)
    end

    def current_user_login(test_role)
      ws_info = {
              role: test_role.id,
              workspace_info: [
                { workspace_id: new_ws.display_id, observer_of: [], member_of: [group.id], roles: [{ role_id: test_role.id, role_type: 2 }] }
              ]
            }
      user = add_test_esm_agent(@account, ws_info)
      login_as(user)
    end
  end
end
