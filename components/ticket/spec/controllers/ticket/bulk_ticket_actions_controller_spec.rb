# frozen_string_literal: true
require_relative '../../spec_helper'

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
    def create_dummy_ticket
      tkt1 = create_ticket(status: (::Ticket::TicketField::TicketStatus::OPEN), responder_id: Account.current.id)
      tkt2 = create_ticket(status: (::Ticket::TicketField::TicketStatus::OPEN))
      { ids: ([tkt1.display_id, tkt2.display_id]), status: (::Ticket::TicketField::TicketStatus::CLOSED), priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent], group_id: create_group(@account, name: 'Bulk123').id, tags: (["#{Faker::Lorem.characters(number: 10)},#{Faker::Lorem.characters(number: 10)}", "#{Faker::Lorem.characters(number: 10)}"]) }
    end
    def ticket1
      create_ticket(status: (::Ticket::TicketField::TicketStatus::OPEN), responder_id: Account.current.id)
    end
    def esm_failed_tickets_stubs_method

      allow_any_instance_of(Workspace).to receive(:incident_enabled?).and_return(false)
      Account.current.workspaces.primary_workspace.make_current
      allow_any_instance_of(Workspace).to receive(:ticket_fields_from_cache).and_return(Account.current.ticket_fields_from_cache)

    end
    def esm_failed_tickets_unstub_method

    end
    def enable_business_rule
      @account.features.business_rules.create
    end
    def disable_business_rule
      @account.features.business_rules.destroy
    end
    def get_reply_params(ids)
      { ids: ids, reply: ({ body: 'We are looking into it.', user_id: @agent.id }) }
    end
    def business_rule_params
      { flags: 15, rule_data: ({ action_data: ({ action: ([{ name: (['responder_id']), property: 'mandate' }]) }), condition_data: ({ any: ([{ name: 'status', value: (%w[2 3 4]), operator: 'includes', evaluate_on: 'ticket' }]) }) }) }
    end
    def user_with_group_ticket_privilege
      role = create_role(name: Faker::Name.name, privilege_list: (%w[manage_tickets edit_ticket_properties]))
      role_arr = [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'] }]
      add_agent(@account, name: Faker::Name.name, active: 1, user_roles_attributes: role_arr)
    end
    def user_with_assigned_ticket_privilege
      role = create_role(name: Faker::Name.name, privilege_list: (%w[manage_tickets edit_ticket_properties]))
      role_arr = [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }]
      add_agent(@account, name: Faker::Name.name, active: 1, user_roles_attributes: role_arr)
    end

    context 'when account is MSP', account_mode: :msp do
      let(:role) { create_role(privilege_list: %w[manage_tickets edit_ticket_properties]) }
      let(:global_workspace_id) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
      let(:client1) { create_client }
      let(:client2) { create_client }
      let(:group) { create_group(@account, { workspace_id: global_workspace_id }) }
      let!(:user) { add_agent(@account, { role: role.id, user_roles_attributes: user_role_attributes, group_id: group_id, workspace_info: workspace_info }) }
      let(:group_id) { nil }
      let(:workspace_info) { [] }
      let(:ticket1) { create_ticket({workspace_id: client1.display_id}) }
      let(:ticket2) { create_ticket({workspace_id: client2.display_id}) }
      let(:ticket_display_ids) { [ticket1.display_id, ticket2.display_id] }
      let(:priority) { TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent] }

      before do
        login_as(user)
      end

      context 'when msp_client_acl is enabled' do
        before do
          @account.enable_msp_client_acl!
        end

        after do
          @account.clear_msp_client_acl!
        end

        context 'when user has access to all clients' do
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, assignment_scope: scope }
            ]
          end

          context 'when scope is entire_helpdesk' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

            it 'updates the tickets' do
              Sidekiq::Testing.inline! do
                put :update_multiple, params: construct_params({ids: ticket_display_ids, priority: priority})[:params]
              end
              expect(response).to have_http_status(:ok)
              expect(ticket1.reload.priority).to eq(priority)
              expect(ticket2.reload.priority).to eq(priority)
            end
          end

          context 'when scope is specified_groups' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
            let(:ticket1) { create_ticket({workspace_id: client1.display_id}, group) }
            let(:ticket2) { create_ticket({workspace_id: client2.display_id}, group) }
            let(:group_id) { group.id }

            it 'updates the tickets' do
              Sidekiq::Testing.inline! do
                put :update_multiple, params: construct_params({ids: ticket_display_ids, priority: priority})[:params]
              end
              expect(response).to have_http_status(:ok)
              expect(ticket1.reload.priority).to eq(priority)
              expect(ticket2.reload.priority).to eq(priority)
            end

            context 'when group is not assigned to the ticket' do
              let(:ticket1) { create_ticket({workspace_id: client1.display_id}) }
              let(:ticket2) { create_ticket({workspace_id: client2.display_id}) }
              let(:workspace_info) do
                [
                  {
                    workspace_id: global_workspace_id,
                    observer_of: [],
                    member_of: [group_id],
                    roles: [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['specified_groups'], group_id: group_id }]
                  }
                ]
              end

              it 'renders partial success response' do
                put :update_multiple, params: construct_params({ids: ticket_display_ids, priority: priority})[:params]
                expect(response).to have_http_status(:multi_status)
                expect(parsed_response['errors'][0]).to eq({
                  'ids' => ticket_display_ids,
                  'code' => 'access_denied',
                  'message' => 'You are not authorized to perform this action.'
                })
              end
            end
          end

          context 'when scope is member_groups' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
            let(:ticket1) { create_ticket({workspace_id: client1.display_id}, group) }
            let(:ticket2) { create_ticket({workspace_id: client2.display_id}, group) }
            let(:group_id) { group.id }

            it 'updates the tickets' do
              Sidekiq::Testing.inline! do
                put :update_multiple, params: construct_params({ids: ticket_display_ids, priority: priority})[:params]
              end
              expect(response).to have_http_status(:ok)
              expect(ticket1.reload.priority).to eq(priority)
              expect(ticket2.reload.priority).to eq(priority)
            end

            context 'when group is not assigned to the ticket' do
              let(:ticket1) { create_ticket({workspace_id: client1.display_id}) }
              let(:ticket2) { create_ticket({workspace_id: client2.display_id}) }

              it 'renders partial success response' do
                put :update_multiple, params: construct_params({ids: ticket_display_ids, priority: priority})[:params]
                expect(response).to have_http_status(:multi_status)
                expect(parsed_response['errors'][0]).to eq({
                  'ids' => ticket_display_ids,
                  'code' => 'access_denied',
                  'message' => 'You are not authorized to perform this action.'
                })
              end
            end
          end

          context 'when scope is assigned_items' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
            let(:ticket1) { create_ticket({workspace_id: client1.display_id, responder_id: user.id}) }
            let(:ticket2) { create_ticket({workspace_id: client2.display_id, responder_id: user.id}) }

            it 'updates the tickets' do
              Sidekiq::Testing.inline! do
                put :update_multiple, params: construct_params({ids: ticket_display_ids, priority: priority})[:params]
              end
              expect(response).to have_http_status(:ok)
              expect(ticket1.reload.priority).to eq(priority)
              expect(ticket2.reload.priority).to eq(priority)
            end

            context 'when ticket is not assigned to the user' do
              let(:ticket1) { create_ticket({workspace_id: client1.display_id, responder_id: nil}) }
              let(:ticket2) { create_ticket({workspace_id: client2.display_id, responder_id: nil}) }

              it 'renders partial success response' do
                put :update_multiple, params: construct_params({ids: ticket_display_ids, priority: priority})[:params]
                expect(response).to have_http_status(:multi_status)
                expect(parsed_response['errors'][0]).to eq({
                  'ids' => ticket_display_ids,
                  'code' => 'access_denied',
                  'message' => 'You are not authorized to perform this action.'
                })
              end
            end
          end
        end

        context 'when user has access to specific clients' do
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: client1.display_id, assignment_scope: scope }
            ]
          end

          context 'when scope is entire_helpdesk' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

            it 'renders partial success response' do
              put :update_multiple, params: construct_params({ids: ticket_display_ids, priority: priority})[:params]
              expect(response).to have_http_status(:multi_status)
              expect(parsed_response['errors'][0]).to eq({
                'ids' => [ticket2.display_id],
                'code' => 'access_denied',
                'message' => 'You are not authorized to perform this action.'
              })
            end
          end

          context 'when scope is specified_groups' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
            let(:ticket1) { create_ticket({workspace_id: client1.display_id}, group) }
            let(:ticket2) { create_ticket({workspace_id: client2.display_id}, group) }
            let(:group_id) { group.id }

            it 'renders partial success response' do
              put :update_multiple, params: construct_params({ids: ticket_display_ids, priority: priority})[:params]
              expect(response).to have_http_status(:multi_status)
              expect(parsed_response['errors'][0]).to eq({
                'ids' => [ticket2.display_id],
                'code' => 'access_denied',
                'message' => 'You are not authorized to perform this action.'
              })
            end

            context 'when group is not assigned to the ticket' do
              let(:ticket1) { create_ticket({workspace_id: client1.display_id}) }
              let(:ticket2) { create_ticket({workspace_id: client2.display_id}) }

              it 'renders partial success response' do
                put :update_multiple, params: construct_params({ids: ticket_display_ids, priority: priority})[:params]
                expect(response).to have_http_status(:multi_status)
                expect(parsed_response['errors'][0]).to eq({
                  'ids' => ticket_display_ids,
                  'code' => 'access_denied',
                  'message' => 'You are not authorized to perform this action.'
                })
              end
            end
          end

          context 'when scope is member_groups' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
            let(:ticket1) { create_ticket({workspace_id: client1.display_id}, group) }
            let(:ticket2) { create_ticket({workspace_id: client2.display_id}, group) }
            let(:group_id) { group.id }

            it 'renders partial success response' do
              put :update_multiple, params: construct_params({ids: ticket_display_ids, priority: priority})[:params]
              expect(response).to have_http_status(:multi_status)
              expect(parsed_response['errors'][0]).to eq({
                'ids' => [ticket2.display_id],
                'code' => 'access_denied',
                'message' => 'You are not authorized to perform this action.'
              })
            end

            context 'when group is not assigned to the ticket' do
              let(:ticket1) { create_ticket({workspace_id: client1.display_id}) }
              let(:ticket2) { create_ticket({workspace_id: client2.display_id}) }

              it 'renders partial success response' do
                put :update_multiple, params: construct_params({ids: ticket_display_ids, priority: priority})[:params]
                expect(response).to have_http_status(:multi_status)
                expect(parsed_response['errors'][0]).to eq({
                  'ids' => ticket_display_ids,
                  'code' => 'access_denied',
                  'message' => 'You are not authorized to perform this action.'
                })
              end
            end
          end

          context 'when scope is assigned_items' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
            let(:ticket1) { create_ticket({workspace_id: client1.display_id, responder_id: user.id}) }
            let(:ticket2) { create_ticket({workspace_id: client2.display_id, responder_id: user.id}) }

            it 'renders partial success response' do
              put :update_multiple, params: construct_params({ids: ticket_display_ids, priority: priority})[:params]
              expect(response).to have_http_status(:multi_status)
              expect(parsed_response['errors'][0]).to eq({
                'ids' => [ticket2.display_id],
                'code' => 'access_denied',
                'message' => 'You are not authorized to perform this action.'
              })
            end

            context 'when ticket is not assigned to the user' do
              let(:ticket1) { create_ticket({workspace_id: client1.display_id, responder_id: nil}) }
              let(:ticket2) { create_ticket({workspace_id: client2.display_id, responder_id: nil}) }

              it 'renders partial success response' do
                put :update_multiple, params: construct_params({ids: ticket_display_ids, priority: priority})[:params]
                expect(response).to have_http_status(:multi_status)
                expect(parsed_response['errors'][0]).to eq({
                  'ids' => ticket_display_ids,
                  'code' => 'access_denied',
                  'message' => 'You are not authorized to perform this action.'
                })
              end
            end
          end
        end
      end

      context 'when msp_client_acl is disabled' do
        let(:user_role_attributes) do
          [
            { role_id: role.id, workspace_id: global_workspace_id, assignment_scope: scope }
          ]
        end

        context 'when scope is specified_groups' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
          let(:ticket1) { create_ticket({workspace_id: client1.display_id}, group) }
          let(:ticket2) { create_ticket({workspace_id: client2.display_id}, group) }
          let(:group_id) { group.id }

          it 'updates the tickets' do
            Sidekiq::Testing.inline! do
              put :update_multiple, params: construct_params({ids: ticket_display_ids, priority: priority})[:params]
            end
            expect(response).to have_http_status(:ok)
            expect(ticket1.reload.priority).to eq(priority)
            expect(ticket2.reload.priority).to eq(priority)
          end
        end

        context 'when scope is assigned_items' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
          let(:ticket1) { create_ticket({workspace_id: client1.display_id, responder_id: user.id}) }
          let(:ticket2) { create_ticket({workspace_id: client2.display_id, responder_id: user.id}) }

          it 'updates the tickets' do
            Sidekiq::Testing.inline! do
              put :update_multiple, params: construct_params({ids: ticket_display_ids, priority: priority})[:params]
            end
            expect(response).to have_http_status(:ok)
            expect(ticket1.reload.priority).to eq(priority)
            expect(ticket2.reload.priority).to eq(priority)
          end
        end
      end
    end

    describe '#Ticket list enhancements' do
      def tickets(count)
        tickets = []
        count.times do
          tickets << create_ticket
        end
        tickets
      end

      before(:each) do
        stub_private_api
      end

      it 'handles bulk action with more than 100 ticket ids and should fail' do
        ids = (1..110).to_a
        put :update_multiple, params: construct_params(ids: ids)[:params]
        assert_response 400
        result = parse_response(response.body).deep_symbolize_keys
        expect(result[:errors][0][:field]).to eq('ids')
        expect(result[:errors][0][:message]).to eq('max_ticket_count_limit_exceeded')
      end

      it 'perform bulk actions on selected tickets' do
        multi_tickets = tickets(50)
        ticket_display_ids = multi_tickets.map(&:display_id)
        group_id = create_group(@account, name: 'Bulk123').id
        params = { ids: ticket_display_ids, status: ::Ticket::TicketField::TicketStatus::PENDING, priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent], group_id: group_id }
        Sidekiq::Testing.inline! do
          put :update_multiple, params: construct_params(params)[:params]
        end
        assert_response(200)
        multi_tickets.each do |ticket|
          assert Helpdesk::Ticket.find_by(display_id: ticket.display_id).status == params[:status]
          assert Helpdesk::Ticket.find_by(display_id: ticket.display_id).priority == params[:priority]
          assert Helpdesk::Ticket.find_by(display_id: ticket.display_id).group_id == params[:group_id]
        end
      end
    end

    it('bulk action without ticket ids') do
      put(:update_multiple, construct_params({}))
      assert_response(400)
      match_json([bad_request_error_pattern('ids', :missing_field)])
    end
    it('bulk action with invalid ticket ids') do
      ids = [88888, 99999]
      put(:update_multiple, construct_params(ids: ids))
      assert_response(207)
      result = parse_response(@response.body).deep_symbolize_keys
      size = ids.size
      expect(result[:success]).to(eq('partial'))
      expect(result[:total_count]).to(eq(size))
      expect(result[:success_count]).to(eq((size - size)))
      expect(result[:failed_count]).to(eq(size))
    end
    it('bulk action with more than 100 ticket ids') do
      put(:update_multiple, construct_params(ids: (1..101).to_a))
      assert_response(400)
      result = parse_response(response.body).deep_symbolize_keys
      expect(result[:errors][0][:field]).to(eq('ids'))
      expect(result[:errors][0][:message]).to(eq('max_ticket_count_limit_exceeded'))
    end
    it('bulk action with any random params') do
      params = { test1: 'sample1', test2: 'sample2' }
      put(:update_multiple, construct_params(params))
      assert_response(400)
      match_json([bad_request_error_pattern(:test1, :invalid_field, message: 'Unexpected/invalid field in request'), bad_request_error_pattern(:test2, :invalid_field, message: 'Unexpected/invalid field in request')])
    end
    it('bulk action with unsupported ticket fields') do
      params = { subject: 'sample ticket', display_id: 1 }
      put(:update_multiple, construct_params(params))
      assert_response(400)
      match_json([bad_request_error_pattern(:subject, :invalid_field, message: 'Unexpected/invalid field in request'), bad_request_error_pattern(:display_id, :invalid_field, message: 'Unexpected/invalid field in request')])
    end
    it('bulk action with invalid data type') do
      params = { ids: 1, source: 'sample source', status: ([1]), urgency: ({ test_key: 'test value' }), impact: 'sample impact', priority: '1', group_id: -rand((1..10)), responder_id: 'sampel responder_id', department_id: 32.32, tags: 'tag1,tag2', category: 10, sub_category: 11, item_category: 12, custom_fields: ([1]), reply: 'Test reply' }
      put(:update_multiple, construct_params(params))
      assert_response(400)
      match_json([bad_request_error_pattern(:ids, :datatype_mismatch, expected_data_type: (Array), given_data_type: (Integer), prepend_msg: :input_received), bad_request_error_pattern(:source, :datatype_mismatch, expected_data_type: (Integer), given_data_type: (String), prepend_msg: :input_received), bad_request_error_pattern(:status, :datatype_mismatch, expected_data_type: (Integer), given_data_type: (Array), prepend_msg: :input_received), bad_request_error_pattern(:urgency, :datatype_mismatch, expected_data_type: (Integer), given_data_type: 'key/value pair', prepend_msg: :input_received), bad_request_error_pattern(:impact, :datatype_mismatch, expected_data_type: (Integer), given_data_type: (String), prepend_msg: :input_received), bad_request_error_pattern(:priority, :datatype_mismatch, expected_data_type: (Integer), given_data_type: (String), prepend_msg: :input_received), bad_request_error_pattern(:group_id, :datatype_mismatch, expected_data_type: 'Positive Integer', code: :invalid_value), bad_request_error_pattern(:responder_id, :datatype_mismatch, expected_data_type: 'Positive Integer', given_data_type: (String), prepend_msg: :input_received), bad_request_error_pattern(:department_id, :datatype_mismatch, expected_data_type: 'Positive Integer', given_data_type: (Float), prepend_msg: :input_received), bad_request_error_pattern(:tags, :datatype_mismatch, expected_data_type: (Array), given_data_type: (String), prepend_msg: :input_received), bad_request_error_pattern(:category, :datatype_mismatch, expected_data_type: (String), given_data_type: (Integer), prepend_msg: :input_received), bad_request_error_pattern(:sub_category, :datatype_mismatch, expected_data_type: (String), given_data_type: (Integer), prepend_msg: :input_received), bad_request_error_pattern(:item_category, :datatype_mismatch, expected_data_type: (String), given_data_type: (Integer), prepend_msg: :input_received), bad_request_error_pattern(:reply, :datatype_mismatch, expected_data_type: 'key/value pair', given_data_type: (String), prepend_msg: :input_received), bad_request_error_pattern(:body, :missing_field), bad_request_error_pattern(:user_id, :missing_field)])
    end
    it('bulk action with urgency impact wihtout feature') do
      begin
        (allow_any_instance_of(Account).to(receive(:urgency_impact_present?).and_return(false))
         params = { ids: ([1]), urgency: TicketConstants::URGENCY_KEYS_BY_TOKEN[:high], impact: TicketConstants::IMPACT_KEYS_BY_TOKEN[:high] }
         put(:update_multiple, construct_params(params))
         assert_response(400)
         match_json([bad_request_error_pattern(:urgency, :require_feature_for_attribute, code: :inaccessible_field, attribute: 'urgency', feature: :urgency_impact), bad_request_error_pattern(:impact, :require_feature_for_attribute, code: :inaccessible_field, attribute: 'impact', feature: :urgency_impact)]))
      ensure

      end
    end
    it('bulk action with default category wihtout feature') do
      begin
        (allow_any_instance_of(Account).to(receive(:features_included?).and_return(false))
         params = { ids: ([1]), category: 'Hardware', sub_category: 'Computer', item_category: 'Mac' }
         put(:update_multiple, construct_params(params))
         assert_response(400)
         match_json([bad_request_error_pattern(:default_category, :require_feature_for_attribute, code: :inaccessible_field, attribute: 'default_category', feature: :default_category)]))
      ensure

      end
    end
    it('bulk reply with unsupported fields') do
      params = { ids: ([1, 2]), reply: ({ title: 'sample bulk reply title', body: 'sample bulk reply details', source: 10, notable_id: 11 }) }
      put(:update_multiple, construct_params(params))
      assert_response(400)
      match_json([bad_request_error_pattern(:title, :invalid_field, message: 'Unexpected/invalid field in request'), bad_request_error_pattern(:source, :invalid_field, message: 'Unexpected/invalid field in request'), bad_request_error_pattern(:notable_id, :invalid_field, message: 'Unexpected/invalid field in request')])
    end
    it('bulk reply with cloud file attachments and unsupported field') do
      params = { ids: ([1, 2]), reply: ({ cloud_file_attachments: ([{ name: 'Test', link: 'https://drive.google.com/', provider: 'google_drive', application_id: 1 }]) }) }
      put(:update_multiple, construct_params(params))
      assert_response(400)
      match_json([bad_request_error_pattern(:application_id, :invalid_field, message: 'Unexpected/invalid field in request')])
    end
    it('bulk reply with invalid data type') do
      params = { ids: ([1, 2]), reply: ({ body: (['this is a sample reply']), user_id: '95', attachments: 1, shared_attachments: 2, cloud_file_attachments: ([1, 2, 3]) }) }
      put(:update_multiple, construct_params(params))
      assert_response(400)
      match_json([bad_request_error_pattern(:body, :datatype_mismatch, expected_data_type: (String), given_data_type: (Array), prepend_msg: :input_received), bad_request_error_pattern(:user_id, :datatype_mismatch, expected_data_type: 'Positive Integer', given_data_type: (String), prepend_msg: :input_received), bad_request_error_pattern(:attachments, :datatype_mismatch, expected_data_type: (Array), given_data_type: (Integer), prepend_msg: :input_received), bad_request_error_pattern(:shared_attachments, :datatype_mismatch, expected_data_type: (Array), given_data_type: (Integer), prepend_msg: :input_received)])
    end
    it('bulk action with invalid source status urgency impact priority') do
      tkt_source = Account.current.ticket_sources_from_cache.map(&:choice_id).join(',')
      tkt_status = Account.current.ticket_status_values_from_cache.map(&:status_id).join(',')
      tkt_urgency = ::Ticket::ApiTicketConstants::URGENCIES.join(',')
      tkt_impact = ::Ticket::ApiTicketConstants::IMPACTS.join(',')
      tkt_priority = ::Ticket::ApiTicketConstants::PRIORITIES.join(',')
      params = { ids: ([1, 2]), source: 20, status: 7, urgency: 8, impact: 9, priority: 10 }
      put(:update_multiple, construct_params(params))
      assert_response(400)
      match_json([bad_request_error_pattern(:source, :not_included, list: tkt_source, code: :invalid_value), bad_request_error_pattern(:status, :not_included, list: tkt_status, code: :invalid_value), bad_request_error_pattern(:urgency, :not_included, list: tkt_urgency, code: :invalid_value), bad_request_error_pattern(:impact, :not_included, list: tkt_impact, code: :invalid_value), bad_request_error_pattern(:priority, :not_included, list: tkt_priority, code: :invalid_value)])
    end
    it('bulk action with invalid agent group department') do
      params = { ids: ([@account.tickets.first.display_id, @account.tickets.last.display_id]), responder_id: 90001, group_id: 90002, department_id: 90003 }
      put(:update_multiple, construct_params(params))
      assert_response(400)
      match_json([bad_request_error_pattern(:responder_id, nil, append_msg: 'Invalid Responder', code: :invalid_value), bad_request_error_pattern(:group_id, nil, append_msg: 'Invalid Group', code: :invalid_value), bad_request_error_pattern(:department_id, nil, append_msg: 'Invalid Department', code: :invalid_value)])
    end
    it('bulk action with custom field dropdownbox with invalid choice') do
      clear_ticket_fields_from_cache
      clear_custom_dropdown_fields_from_cache
      choices = ['choice 1', 'choice 2', 'choice 3']
      dropdown_tkt_field = create_custom_field_dropdown(Faker::Lorem.words.first, choices)
      field_name = dropdown_tkt_field.name.split("_#{@account.id}").first
      params = { ids: ([@account.tickets.first.display_id]), custom_fields: ({ "#{field_name}": 'choice 4' }) }
      put(:update_multiple, construct_params(params))
      assert_response(400)
      match_json([bad_request_error_pattern("#{field_name}", nil, append_msg: 'Invalid Value', code: :invalid_value)])
    end
    it('bulk action with custom field multiselect dropdownbox with invalid choices') do
      primary_ws_id = Workspace.primary_workspace_display_id
      Account.current.workspaces_from_cache_by_display_ids[primary_ws_id].make_current
      ms_tkt_field = create_multiselect_dropdown_field(['India', 'Australia', 'England', 'New Zealand'], primary_ws_id)
      field_name = ::Ticket::ApiTicketHelper.display_name(ms_tkt_field.name)
      params = { ids: ([@account.tickets.first.display_id]), custom_fields: ({ "#{field_name}": (['MSD 1', 'MSD 2']) }) }
      put(:update_multiple, construct_params(params))
      assert_response(400)
      match_json([bad_request_error_pattern("#{field_name}", nil, append_msg: 'Invalid Value', code: :invalid_value)])
    end
    it('bulk action with default dependent field with invalid choices') do
      display_ids = [@account.tickets.first.display_id]
      params = { ids: display_ids, category: 'Hardware_', sub_category: 'Computer', item_category: 'Mac' }
      put(:update_multiple, construct_params(params))
      assert_response(400)
      match_json([bad_request_error_pattern(:category, nil, append_msg: 'Invalid Value', code: :invalid_value)])
      params = { ids: display_ids, category: 'Hardware', sub_category: 'Computer_', item_category: 'Mac' }
      put(:update_multiple, construct_params(params))
      assert_response(400)
      match_json([bad_request_error_pattern(:sub_category, nil, append_msg: 'Invalid Value', code: :invalid_value)])
      params = { ids: display_ids, category: 'Hardware', sub_category: 'Computer', item_category: 'Mac_' }
      put(:update_multiple, construct_params(params))
      assert_response(400)
      match_json([bad_request_error_pattern(:item_category, nil, append_msg: 'Invalid Value', code: :invalid_value)])
    end
    it('bulk action with custom dependent field with invalid choices') do
      begin
        (stub_private_api
         clear_ticket_fields_from_cache
         dependent_fields = %w[test_custom_country test_custom_state test_custom_city]
         dependent_tkt_field = create_dependent_custom_field(dependent_fields)
         display_ids = [@account.tickets.first.display_id]
         delete_nested_fields_from_cache
         params = { ids: display_ids, custom_fields: ({ "#{dependent_fields[0]}": 'India', "#{dependent_fields[1]}": 'Tamil Nadu', "#{dependent_fields[2]}": 'Chennai' }) }
         put(:update_multiple, construct_params(params))
         assert_response(400)
         match_json([bad_request_error_pattern("#{dependent_fields[0]}", nil, append_msg: 'Invalid Value', code: :invalid_value)])
         params = { ids: display_ids, custom_fields: ({ "#{dependent_fields[0]}": 'Australia', "#{dependent_fields[1]}": 'Tamil Nadu', "#{dependent_fields[2]}": 'Chennai' }) }
         put(:update_multiple, construct_params(params))
         assert_response(400)
         match_json([bad_request_error_pattern("#{dependent_fields[1]}", nil, append_msg: 'Invalid Value', code: :invalid_value)])
         params = { ids: display_ids, custom_fields: ({ "#{dependent_fields[0]}": 'Australia', "#{dependent_fields[1]}": 'New South Wales', "#{dependent_fields[2]}": 'Chennai' }) }
         put(:update_multiple, construct_params(params))
         assert_response(400)
         match_json([bad_request_error_pattern("#{dependent_fields[2]}", nil, append_msg: 'Invalid Value', code: :invalid_value)]))
      ensure
        (dependent_tkt_field.destroy if dependent_tkt_field
         stub_public_api)
      end
    end
    it('throw error when deactivated agent is tried from bulk actions') do
      user = add_test_agent
      user.deleted = true
      user.save
      tkt1, tkt2 = create_ticket, create_ticket
      params = { ids: ([tkt1.display_id, tkt2.display_id]), responder_id: user.id }
      put(:update_multiple, construct_params(params))
      assert_response(400)
      match_json([bad_request_error_pattern(:responder_id, nil, append_msg: 'Invalid Responder', code: :invalid_value)])
    end
    it('throw error when invalid agent group combo is tried from bulk actions') do
      group = create_group(@account)
      tkt = create_ticket(status: (::Ticket::TicketField::TicketStatus::OPEN))
      params = { ids: ([tkt.display_id]), responder_id: @agent.id, group_id: group.id }
      put(:update_multiple, construct_params(params))
      assert_response(400)
      match_json([bad_request_error_pattern(:responder_id, nil, append_msg: "Assigned agent isn't a member of the group.", code: :invalid_value)])
    end
    it('throw error when invalid agent combo is tried from bulk actions') do
      agent = add_test_agent
      group1 = create_group_with_agents(@account, agent_list: ([@agent.id]), observer_list: ([agent.id]))
      group2 = create_group(@account)
      tkt1 = create_ticket({ status: (::Ticket::TicketField::TicketStatus::OPEN) }, group1)
      tkt2 = create_ticket({ status: (::Ticket::TicketField::TicketStatus::OPEN) }, group2)
      display_ids = [tkt1.display_id, tkt2.display_id]
      params = { ids: display_ids, responder_id: @agent.id }
      Sidekiq::Testing.inline! { put(:update_multiple, construct_params(params)) }
      assert_response(207)
      result = parse_response(@response.body).deep_symbolize_keys
      size = display_ids.size
      expect(result[:success]).to(eq('partial'))
      expect(result[:total_count]).to(eq(size))
      expect(result[:success_count]).to(eq((size - 1)))
      expect(result[:failed_count]).to(eq((size - 1)))
      expect(result[:errors][0][:ids]).to(eq([tkt2.display_id]))
      expect(result[:errors][0][:code]).to(eq('violated_agent_groups_items'))
    end
    it('throw error when invalid agent of workspace being  tried through bulk actions') do
      test_role = create_role({ name: "role_#{SecureRandom.hex(6)}", privilege_list: %w(manage_tickets edit_ticket_properties) })
      new_workspace = create_workspaces
      test_agent_new_ws = add_test_esm_agent(@account, workspace_info: [
        { workspace_id: new_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }] }
      ])

      test_agent = add_test_esm_agent(@account, workspace_info: [
        { workspace_id: Workspace.primary_workspace_display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }] } ,
        { workspace_id: new_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }] }
      ])
      Workspace.primary_workspace.make_current
      login_as(test_agent)
      tkt1 = create_ticket(status: (::Ticket::TicketField::TicketStatus::OPEN), responder_id: test_agent.id, workspace_id: Workspace.primary_workspace_display_id)
      tkt2 = create_ticket(status: (::Ticket::TicketField::TicketStatus::OPEN), responder_id: test_agent.id, workspace_id: new_workspace.display_id)
      display_ids = [tkt1.display_id, tkt2.display_id]

      params = { ids: display_ids, responder_id: test_agent_new_ws.id }
      Sidekiq::Testing.inline! { put(:update_multiple, construct_params(params)) }
      assert_response(207)
      result = parse_response(@response.body).deep_symbolize_keys
      size = display_ids.size
      expect(result[:success]).to(eq('partial'))
      expect(result[:total_count]).to(eq(size))
      expect(result[:success_count]).to(eq((size - 1)))
      expect(result[:failed_count]).to(eq((size - 1)))
      expect(result[:errors][0][:ids]).to(eq([tkt1.display_id]))
      expect(result[:errors][0][:code]).to(eq('workspace_configurations_violated'))
    end
    it('not perform bulk close on selected tickets if closure rules are not satisfied') do
      begin
        (Config.destroy_closure_rules_ticket!
         closure_rules = create_ticket_closure_rules_config(config: ({ ticket: ({ incident: ({ closed: (['check_ticket_time_tracker']), resolved: ([]) }), service_request: ({ closed: ([]), resolved: ([]) }) }) }))
         tkt1 = create_ticket({ status: (::Ticket::TicketField::TicketStatus::OPEN), responder_id: @agent.id }, @group)
         tkt2 = create_ticket({ status: (::Ticket::TicketField::TicketStatus::OPEN), responder_id: @agent.id }, @group)
         display_ids = [tkt1.display_id, tkt2.display_id]
         params = { ids: display_ids, status: 5 }
         put(:update_multiple, construct_params(params))
         assert_response(207)
         result = parse_response(@response.body).deep_symbolize_keys
         expect(result[:success]).to(eq('partial'))
         expect(result[:total_count]).to(eq(display_ids.size))
         expect(result[:success_count]).to(eq(0))
         expect(result[:failed_count]).to(eq(display_ids.size))
         expect(result[:errors][0][:ids]).to(eq(display_ids))
         expect(result[:errors][0][:code]).to(eq('violated_closure_rules'))
         expect(tkt1.reload.status).to(eq(::Ticket::TicketField::TicketStatus::OPEN))
         expect(tkt2.reload.status).to(eq(::Ticket::TicketField::TicketStatus::OPEN)))
      ensure
        closure_rules.destroy
      end
    end
    it('perform bulk close on selected tickets if closure rules are satisfied') do
      begin
        (stub_private_api
         Config.destroy_closure_rules_ticket!
         closure_rules = create_ticket_closure_rules_config(config: ({ ticket: ({ incident: ({ closed: (['check_ticket_incompleted_tasks']), resolved: ([]) }), service_request: ({ closed: ([]), resolved: ([]) }) }) }))
         tkt1 = create_ticket({ status: (::Ticket::TicketField::TicketStatus::OPEN), responder_id: @agent.id }, @group)
         tkt2 = create_ticket({ status: (::Ticket::TicketField::TicketStatus::OPEN), responder_id: @agent.id }, @group)
         display_ids = [tkt1.display_id, tkt2.display_id]
         params = { ids: display_ids, status: 5 }
         Sidekiq::Testing.inline! { put(:update_multiple, construct_params(params)) }
         assert_response(200)
         expect(tkt1.reload.status).to(eq(params[:status]))
         expect(tkt2.reload.status).to(eq(params[:status])))
      ensure
        (closure_rules.destroy
         stub_public_api)
      end
    end
    it('not perform bulk close on selected tickets if resolution business rules are not satisfied') do
      begin
        need_to_disable_br = false
        unless @account.business_rules_enabled?
          need_to_disable_br = true
          enable_business_rule
        end
        resolution_br = create_business_rule({
          rule_data: ({
            action_data: ({ action: ([{ name: (['resolution_notes_data']), property: 'mandate' }]) }),
            condition_data: ({
              all: ([
                { name: 'status', value: ::Ticket::TicketField::TicketStatus::RESOLVED_STATUSES.map(&:to_s), operator: 'includes', evaluate_on: 'ticket' }
              ])
            })
          }),
          flags: 5
        })
        tkt1 = create_ticket({ status: (::Ticket::TicketField::TicketStatus::OPEN)})
        tkt2 = create_ticket({ status: (::Ticket::TicketField::TicketStatus::OPEN)})
        display_ids = [tkt1.display_id, tkt2.display_id]
        params = { ids: display_ids, status: ::Ticket::TicketField::TicketStatus::CLOSED }
        put(:update_multiple, construct_params(params))
        assert_response(200)
      ensure
        resolution_br.destroy if resolution_br
        disable_business_rule if need_to_disable_br
      end
    end
    it('perform bulk close on selected tickets if resolution business rules are satisfied') do
      begin
        (stub_private_api
         tkt1 = create_ticket({ status: (::Ticket::TicketField::TicketStatus::OPEN), responder_id: @agent.id, resolution_notes: 'Resolution notes'}, @group)
         tkt2 = create_ticket({ status: (::Ticket::TicketField::TicketStatus::OPEN), responder_id: @agent.id, resolution_notes: 'Resolution notes' }, @group)
         display_ids = [tkt1.display_id, tkt2.display_id]
         params = { ids: display_ids, status: 5 }
         Sidekiq::Testing.inline! { put(:update_multiple, construct_params(params)) }
         assert_response(200)
         expect(tkt1.reload.status).to(eq(params[:status]))
         expect(tkt2.reload.status).to(eq(params[:status])))
      ensure
        stub_public_api
      end
    end
    it('not perform bulk resolved on selected tickets if resolution business rules are not satisfied') do
      begin
        resolution_br = create_business_rule(business_rule_params)
        need_to_disable_br = false
        unless @account.business_rules_enabled?
          need_to_disable_br = true
          enable_business_rule
        end
        tkt1 = create_ticket({ status: (::Ticket::TicketField::TicketStatus::OPEN), responder_id: nil }, @group)
        tkt2 = create_ticket({ status: (::Ticket::TicketField::TicketStatus::OPEN), responder_id: nil }, @group)
        display_ids = [tkt1.display_id, tkt2.display_id]
        params = { ids: display_ids, priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent] }
        put(:update_multiple, construct_params(params))
        assert_response(200)
      ensure
        resolution_br.destroy if resolution_br
        disable_business_rule if need_to_disable_br
      end
    end
    it('perform bulk resolved on selected tickets if resolution business rules are satisfied') do
      begin
        (stub_private_api
         tkt1 = create_ticket({ status: (::Ticket::TicketField::TicketStatus::OPEN), responder_id: @agent.id, resolution_notes: 'Resolution notes'}, @group)
         tkt2 = create_ticket({ status: (::Ticket::TicketField::TicketStatus::OPEN), responder_id: @agent.id, resolution_notes: 'Resolution notes' }, @group)
         display_ids = [tkt1.display_id, tkt2.display_id]
         params = { ids: display_ids, status: 4 }
         Sidekiq::Testing.inline! { put(:update_multiple, construct_params(params)) }
         assert_response(200)
         expect(tkt1.reload.status).to(eq(params[:status]))
         expect(tkt2.reload.status).to(eq(params[:status])))
      ensure
        stub_public_api
      end
    end
    it('not perform bulk action on selected tickets if business rules are not satisfied') do
      begin
        business_rule = create_business_rule(business_rule_params)
        need_to_disable_br = false
        unless @account.business_rules_enabled? then
          need_to_disable_br = true
          enable_business_rule
        end
        tkt1 = create_ticket(status: (::Ticket::TicketField::TicketStatus::OPEN))
        tkt2 = create_ticket(status: (::Ticket::TicketField::TicketStatus::OPEN))
        display_ids = [tkt1.display_id, tkt2.display_id]
        params = { ids: display_ids, priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent] }
        put(:update_multiple, construct_params(params))
        assert_response(200)
      ensure
        (business_rule.destroy
         disable_business_rule if need_to_disable_br)
      end
    end
    it('perform bulk action on selected tickets if business rules are satisfied') do
      begin
        (stub_private_api
         business_rule = create_business_rule(business_rule_params)
         need_to_disable_br = false
         unless @account.business_rules_enabled? then
           need_to_disable_br = true
           enable_business_rule
         end
         tkt1 = create_ticket(status: (::Ticket::TicketField::TicketStatus::OPEN))
         tkt2 = create_ticket(status: (::Ticket::TicketField::TicketStatus::OPEN))
         display_ids = [tkt1.display_id, tkt2.display_id]
         params = { ids: display_ids, priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent], responder_id: @agent.id }
         Sidekiq::Testing.inline! { put(:update_multiple, construct_params(params)) }
         assert_response(200)
         tkt1.reload
         tkt2.reload
         expect(tkt1.priority).to(eq(params[:priority]))
         expect(tkt1.responder_id).to(eq(params[:responder_id]))
         expect(tkt2.priority).to(eq(params[:priority]))
         expect(tkt2.responder_id).to(eq(params[:responder_id])))
      ensure
        (business_rule.destroy
         disable_business_rule if need_to_disable_br
         stub_public_api)
      end
    end
    it('enqueue the bulk action job') do
      current_job_count = Sidekiq::Queue.new('bulk_actions').size
      tkt1 = create_ticket(status: (::Ticket::TicketField::TicketStatus::OPEN))
      display_ids = [tkt1.display_id]
      params = { ids: display_ids, status: (::Ticket::TicketField::TicketStatus::CLOSED) }
      Sidekiq::Testing.disable! { put(:update_multiple, construct_params(params)) }
      assert_response(200)
      now_job_count = Sidekiq::Queue.new('bulk_actions').size
      expect((now_job_count - current_job_count)).to(eq(1))
    end
    it('perform bulk actions on selected tickets') do
      begin
        stub_private_api
        tkt1 = create_ticket(status: ::Ticket::TicketField::TicketStatus::OPEN)
        tkt2 = create_ticket(status: ::Ticket::TicketField::TicketStatus::OPEN)
        display_ids = [tkt1.display_id, tkt2.display_id]
        group_id = create_group(@account, name: 'Bulk123').id
        tags = ["#{Faker::Lorem.characters(number: 10)},#{Faker::Lorem.characters(number: 10)}", "#{Faker::Lorem.characters(number: 10)}"]
        params = { ids: display_ids, status: ::Ticket::TicketField::TicketStatus::CLOSED, priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent], group_id: group_id, tags: tags }
        Sidekiq::Testing.inline! { put(:update_multiple, construct_params(params)) }
        assert_response(200)
        tkt1.reload
        tkt2.reload
        expect(tkt1.status).to(eq(params[:status]))
        expect(tkt1.priority).to(eq(params[:priority]))
        expect(tkt1.group_id).to(eq(params[:group_id]))
        expect(tkt1.tags.map(&:name)).to(match_array(params[:tags]))
        expect(tkt2.status).to(eq(params[:status]))
        expect(tkt2.priority).to(eq(params[:priority]))
        expect(tkt2.group_id).to(eq(params[:group_id]))
        expect(tkt2.tags.map(&:name)).to(match_array(params[:tags]))
      ensure
        stub_public_api
      end
    end
    it('esm failed tickets') do
      begin
        stub_private_api
        esm_failed_tickets_stubs_method
        Sidekiq::Testing.inline! do
          put(:update_multiple, construct_params(create_dummy_ticket))
        end
        result = parse_response(response.body).deep_symbolize_keys
        expect(result[:errors][0][:message]).to(eq('Invalid agent group combination'))
      ensure
        esm_failed_tickets_unstub_method
        stub_public_api
      end
    end
    it('perform bulk actions with group ticket privilege') do
      begin
        (stub_private_api
         user = user_with_group_ticket_privilege
         group = create_group_with_agents(@account, agent_list: ([user.id]))
         tkt1 = create_ticket({ status: (::Ticket::TicketField::TicketStatus::OPEN) }, group)
         tkt2 = create_ticket(status: (::Ticket::TicketField::TicketStatus::OPEN))
         display_ids = [tkt1.display_id, tkt2.display_id]
         params = { ids: display_ids, status: (::Ticket::TicketField::TicketStatus::CLOSED), priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent] }
         @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')
         Sidekiq::Testing.inline! { put(:update_multiple, construct_params(params)) }
         assert_response(207)
         tkt1.reload
         expect(tkt1.status).to(eq(params[:status]))
         expect(tkt1.priority).to(eq(params[:priority]))
         result = parse_response(response.body).deep_symbolize_keys
         size = display_ids.size
         expect(result[:success]).to(eq('partial'))
         expect(result[:total_count]).to(eq(size))
         expect(result[:success_count]).to(eq((size - 1)))
         expect(result[:failed_count]).to(eq((size - 1)))
         expect(result[:errors][0][:ids]).to(eq([tkt2.display_id]))
         expect(result[:errors][0][:code]).to(eq('access_denied')))
      ensure
        stub_public_api
      end
    end
    it('perform bulk actions with assigned ticket privilege') do
      begin
        (stub_private_api
         user = user_with_assigned_ticket_privilege
         tkt1 = create_ticket(status: (::Ticket::TicketField::TicketStatus::OPEN), responder_id: user.id)
         tkt2 = create_ticket(status: (::Ticket::TicketField::TicketStatus::OPEN))
         display_ids = [tkt1.display_id, tkt2.display_id]
         params = { ids: display_ids, status: (::Ticket::TicketField::TicketStatus::CLOSED), priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent] }
         @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')
         Sidekiq::Testing.inline! { put(:update_multiple, construct_params(params)) }
         assert_response(207)
         tkt1.reload
         expect(tkt1.status).to(eq(params[:status]))
         expect(tkt1.priority).to(eq(params[:priority]))
         result = parse_response(response.body).deep_symbolize_keys
         size = display_ids.size
         expect(result[:success]).to(eq('partial'))
         expect(result[:total_count]).to(eq(size))
         expect(result[:success_count]).to(eq((size - 1)))
         expect(result[:failed_count]).to(eq((size - 1)))
         expect(result[:errors][0][:ids]).to(eq([tkt2.display_id]))
         expect(result[:errors][0][:code]).to(eq('access_denied')))
      ensure
        stub_public_api
      end
    end
    it('perform bulk actions with custom field dropdownbox') do
      begin
        (stub_private_api
         clear_ticket_fields_from_cache
         custom_field_dropdown = create_custom_field_dropdown(Faker::Lorem.words.first, ['choice 1', 'choice 2', 'choice 3'])
         field_name = custom_field_dropdown.name.split("_#{@account.id}").first
         tkt1 = create_ticket(status: (::Ticket::TicketField::TicketStatus::OPEN), responder_id: @agent.id)
         tkt2 = create_ticket(status: (::Ticket::TicketField::TicketStatus::OPEN), responder_id: @agent.id)
         display_ids = [tkt1.display_id, tkt2.display_id]
         params = { ids: display_ids, priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent], custom_fields: ({ "#{field_name}": 'choice 2' }) }
         Sidekiq::Testing.inline! { put(:update_multiple, construct_params(params)) }
         assert_response(200)
         tkt1.reload
         tkt2.reload
         ff_name = custom_field_dropdown.flexifield_def_entry.reload.flexifield_name
         expect(tkt1.priority).to(eq(params[:priority]))
         expect(tkt2.priority).to(eq(params[:priority]))
         expect(tkt1.flexifield.send("#{ff_name}")).to(eq(params[:custom_fields]["#{field_name}".to_sym]))
         expect(tkt2.flexifield.send("#{ff_name}")).to(eq(params[:custom_fields]["#{field_name}".to_sym])))
      ensure
        (custom_field_dropdown.destroy
         stub_public_api)
      end
    end
    it('perform bulk actions with custom field multiselect dropdownbox') do
      begin
        (ms_tkt_field = create_multiselect_dropdown_field
         field_choices = ms_tkt_field.picklist_values
         field_choices_ids = field_choices.pluck(:display_id)
         field_name = ::Ticket::ApiTicketHelper.display_name(ms_tkt_field.name)
         tkt1 = create_ticket
         tkt2 = create_ticket
         display_ids = [tkt1.display_id, tkt2.display_id]
         params = { ids: display_ids, custom_fields: ({ "#{field_name}": field_choices.pluck(:value) }) }
         Sidekiq::Testing.inline! { put(:update_multiple, construct_params(params)) }
         assert_response(200)
         tkt1.reload
         tkt2.reload
         tkt1_ms_value_ids = tkt1.multi_select_values.multi_dropdown_data[ms_tkt_field.prefered_ff_col]
         tkt2_ms_value_ids = tkt2.multi_select_values.multi_dropdown_data[ms_tkt_field.prefered_ff_col]
         expect((field_choices_ids - tkt1_ms_value_ids)).to(be_empty)
         expect((field_choices_ids - tkt2_ms_value_ids)).to(be_empty))
      ensure
        ms_tkt_field.destroy
      end
    end
    it('perform bulk actions with default dependent field') do
      begin
        (stub_private_api
         tkt1 = create_ticket
         tkt2 = create_ticket
         display_ids = [tkt1.display_id, tkt2.display_id]
         params = { ids: display_ids, category: 'Hardware', sub_category: 'Computer', item_category: 'Mac' }
         Sidekiq::Testing.inline! { put(:update_multiple, construct_params(params)) }
         assert_response(200)
         tkt1.reload
         tkt2.reload
         expect(tkt1.category).to(eq(params[:category]))
         expect(tkt1.sub_category).to(eq(params[:sub_category]))
         expect(tkt1.item_category).to(eq(params[:item_category]))
         expect(tkt2.category).to(eq(params[:category]))
         expect(tkt2.sub_category).to(eq(params[:sub_category]))
         expect(tkt2.item_category).to(eq(params[:item_category])))
      ensure
        stub_public_api
      end
    end
    it('perform bulk actions with custom dependent field') do
      begin
        (clear_ticket_fields_from_cache
         dependent_fields = %w[test_custom_country test_custom_state test_custom_city]
         dependent_tkt_field = create_dependent_custom_field(dependent_fields)
         tkt1 = create_ticket
         tkt2 = create_ticket
         display_ids = [tkt1.display_id, tkt2.display_id]
         params = { ids: display_ids, custom_fields: ({ "#{dependent_fields[0]}": 'Australia', "#{dependent_fields[1]}": 'New South Wales', "#{dependent_fields[2]}": 'Sydney' }) }
         Sidekiq::Testing.inline! { put(:update_multiple, construct_params(params)) }
         assert_response(200)
         tkt1.reload
         tkt2.reload
         ff_name_l1 = @account.ticket_fields.find_by(name: ("#{dependent_fields[0]}_#{@account.id}")).flexifield_def_entry.flexifield_name
         ff_name_l2 = @account.nested_ticket_fields.find_by(name: ("#{dependent_fields[1]}_#{@account.id}")).flexifield_def_entry.flexifield_name
         ff_name_l3 = @account.nested_ticket_fields.find_by(name: ("#{dependent_fields[2]}_#{@account.id}")).flexifield_def_entry.flexifield_name
         expect(tkt1.flexifield.send(ff_name_l1)).to(eq(params[:custom_fields][:test_custom_country]))
         expect(tkt1.flexifield.send(ff_name_l2)).to(eq(params[:custom_fields][:test_custom_state]))
         expect(tkt1.flexifield.send(ff_name_l3)).to(eq(params[:custom_fields][:test_custom_city]))
         expect(tkt2.flexifield.send(ff_name_l1)).to(eq(params[:custom_fields][:test_custom_country]))
         expect(tkt2.flexifield.send(ff_name_l2)).to(eq(params[:custom_fields][:test_custom_state]))
         expect(tkt2.flexifield.send(ff_name_l3)).to(eq(params[:custom_fields][:test_custom_city])))
      ensure
        dependent_tkt_field.destroy unless dependent_tkt_field.nil?
      end
    end
    it('reply to tickets through bulk reply with wrong user id') do
      tkt = create_ticket(status: (::Ticket::TicketField::TicketStatus::OPEN), responder_id: @agent.id)
      params = get_reply_params([tkt.display_id])
      params[:reply][:user_id] = 99999
      put(:update_multiple, construct_params(params))
      assert_response(400)
      result = parse_response(response.body).symbolize_keys
      expect(result[:errors][0]['message']).to(eq('Must be logged in user'))
    end
    it('reply to tickets through bulk reply') do
      tkt1 = create_ticket(status: (::Ticket::TicketField::TicketStatus::OPEN), responder_id: @agent.id)
      tkt2 = create_ticket(status: (::Ticket::TicketField::TicketStatus::OPEN), responder_id: @agent.id)
      params = get_reply_params([tkt1.display_id, tkt2.display_id])
      Sidekiq::Testing.inline! { put(:update_multiple, construct_params(params)) }
      assert_response(200)
      expect(tkt1.notes.last.body).to(eq(params[:reply][:body]))
      expect(tkt2.notes.last.body).to(eq(params[:reply][:body]))
    end

    context 'when user has only reply_ticket privilege and tries to send only bulk reply request params' do
      it('should allow to bulk reply') do
        test_role = create_role({ name: "role_#{SecureRandom.hex(6)}", privilege_list: %w(manage_tickets reply_ticket) })
        test_agent = add_test_esm_agent(@account, workspace_info: [{ workspace_id: Workspace.primary_workspace_display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }] }])
        login_as(test_agent)
        tkt1 = create_ticket(status: (::Ticket::TicketField::TicketStatus::OPEN), responder_id: test_agent.id)
        tkt2 = create_ticket(status: (::Ticket::TicketField::TicketStatus::OPEN), responder_id: test_agent.id)
        params = { ids: [tkt1.display_id, tkt2.display_id], reply: ({ body: 'We are looking into it.', user_id: test_agent.id }), workspace_id: Workspace.primary_workspace_display_id}

        Sidekiq::Testing.inline! { put(:update_multiple, construct_params(params)) }

        assert_response(200)
        expect(tkt1.notes.last.body).to(eq(params[:reply][:body]))
        expect(tkt2.notes.last.body).to(eq(params[:reply][:body]))
      end
    end

    context 'when user has only reply_ticket privilege and tries to send bulk reply for some tickets of unprivileged workspace' do
      it('should return 207 and allow reply for privileged tickets and return unprivileged ticket ids') do
        test_role = create_role({ name: "role_#{SecureRandom.hex(6)}", privilege_list: %w(manage_tickets reply_ticket) })
        test_agent = add_test_esm_agent(@account, workspace_info: [{ workspace_id: Workspace.primary_workspace_display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }] }])
        login_as(test_agent)
        new_workspace = create_workspaces
        Workspace.primary_workspace.make_current
        tkt1 = create_ticket(status: (::Ticket::TicketField::TicketStatus::OPEN), responder_id: test_agent.id)
        tkt2 = create_ticket(status: (::Ticket::TicketField::TicketStatus::OPEN), responder_id: test_agent.id, workspace_id: new_workspace.display_id)
        params = { ids: [tkt1.display_id, tkt2.display_id], reply: ({ body: 'We are looking into it.', user_id: test_agent.id }), workspace_id: Workspace.primary_workspace_display_id }

        Sidekiq::Testing.inline! { put(:update_multiple, construct_params(params)) }

        assert_response(207)
        result = parse_response(@response.body).deep_symbolize_keys
        expect(result[:success]).to(eq('partial'))
        expect(result[:total_count]).to(eq(2))
        expect(result[:success_count]).to(eq(1))
        expect(result[:failed_count]).to(eq(1))
        expect(result[:errors][0][:ids]).to(eq([tkt2.display_id]))
        expect(result[:errors][0][:code]).to(eq('access_denied'))
      end
    end

    context 'when user has only reply_ticket privilege and tries to send bulk update request for ticket fields along with reply' do
      it('should return 403 and not allow the agent to bulk update') do
        test_role = create_role({ name: "role_#{SecureRandom.hex(6)}", privilege_list: %w(manage_tickets reply_ticket) })
        test_agent = add_test_esm_agent(@account, workspace_info: [{ workspace_id: Workspace.primary_workspace_display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }] }])
        login_as(test_agent)
        tkt1 = create_ticket(status: (::Ticket::TicketField::TicketStatus::OPEN), responder_id: test_agent.id)
        tkt2 = create_ticket(status: (::Ticket::TicketField::TicketStatus::OPEN), responder_id: test_agent.id)
        params = { ids: [tkt1.display_id, tkt2.display_id], status: (::Ticket::TicketField::TicketStatus::CLOSED), priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent], reply: ({ body: 'We are looking into it.', user_id: test_agent.id }), workspace_id: Workspace.primary_workspace_display_id }

        Sidekiq::Testing.inline! { put(:update_multiple, construct_params(params)) }
        assert_response(403)
      end
    end

    context 'when user has only edit_ticket_properties privilege and tries to send empty bulk update/reply request' do
      it('should return 200 and not update anything') do
        test_role = create_role({ name: "role_#{SecureRandom.hex(6)}", privilege_list: %w(manage_tickets edit_ticket_properties) })
        test_agent = add_test_esm_agent(@account, workspace_info: [{ workspace_id: Workspace.primary_workspace_display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }] }])
        login_as(test_agent)
        tkt1 = create_ticket(status: (::Ticket::TicketField::TicketStatus::OPEN), responder_id: test_agent.id)
        tkt2 = create_ticket(status: (::Ticket::TicketField::TicketStatus::OPEN), responder_id: test_agent.id)
        params = { ids: [tkt1.display_id, tkt2.display_id], reply: {}, workspace_id: Workspace.primary_workspace_display_id }

        Sidekiq::Testing.inline! { put(:update_multiple, construct_params(params)) }
        assert_response(200)
      end
    end

    it('reply to tickets through bulk reply with cloud file attachments') do
      tkt = create_ticket(status: (::Ticket::TicketField::TicketStatus::OPEN), responder_id: @agent.id)
      params = get_reply_params([tkt.display_id])
      params[:reply][:cloud_file_attachments] = [{ name: 'test1.jpg', link: 'https://drive.google.com/file/d/test1.jpg', provider: 'google_drive' }, { name: 'test2.jpg', link: 'https://drive.google.com/file/d/test2.jpg', provider: 'google_drive' }]
      Sidekiq::Testing.inline! { put(:update_multiple, construct_params(params)) }
      assert_response(200)
      note = tkt.notes.last
      expect(note.body).to(eq(params[:reply][:body]))
      expect((tkt.notes.last.cloud_files.pluck(:url) - params[:reply][:cloud_file_attachments].map { |c| c[:link] })).to(be_empty)
    end
    it('reply to tickets through bulk reply and add all ticket current cc in note cc') do
      tkt = create_ticket(status: (::Ticket::TicketField::TicketStatus::OPEN), responder_id: @agent.id, cc_emails: ([Faker::Internet.email, Faker::Internet.email]))
      params = get_reply_params([tkt.display_id])
      Sidekiq::Testing.inline! { put(:update_multiple, construct_params(params)) }
      assert_response(200)
      expect(tkt.notes.last.body).to(eq(params[:reply][:body]))
      expect(tkt.notes.last.schema_less_note.cc_emails.size).to(eq(tkt.reload.current_cc_emails.size))
    end
    it('ignore adding bulk reply when user with no reply to ticket privilege') do
      begin
        (stub_private_api
         user = user_with_assigned_ticket_privilege
         tkt = create_ticket(status: (::Ticket::TicketField::TicketStatus::OPEN), responder_id: user.id)
         previous_note_count = tkt.notes.count
         @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(user.single_access_token, 'X')
         params = get_reply_params([tkt.display_id])
         params[:reply][:user_id] = user.id
         params[:status] = Helpdesk::TicketStatus::CLOSED
         Sidekiq::Testing.inline! { put(:update_multiple, construct_params(params)) }
         assert_response(200)
         tkt.reload
         expect(tkt.status).to(eq(params[:status]))
         expect(tkt.notes.count).to(eq(previous_note_count)))
      ensure
        stub_public_api
      end
    end
    it('bulk action with custom field name same as default field name') do
      begin
        (stub_private_api
         field_name = 'priority'
         custom_field_dropdown = create_custom_field_dropdown(field_name, %w[P1 P2 P3])
         Account.current.clear_ticket_fields_from_cache
         tkt1 = create_ticket(status: (::Ticket::TicketField::TicketStatus::OPEN), responder_id: @agent.id)
         tkt2 = create_ticket(status: (::Ticket::TicketField::TicketStatus::OPEN), responder_id: @agent.id)
         display_ids = [tkt1.display_id, tkt2.display_id]
         params = { ids: display_ids, priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent], custom_fields: ({ "#{field_name}": 'P2' }) }
         Sidekiq::Testing.inline! { put(:update_multiple, construct_params(params)) }
         assert_response(200)
         tkt1.reload
         tkt2.reload
         ff_name = custom_field_dropdown.flexifield_def_entry.reload.flexifield_name
         expect(tkt1.priority).to(eq(params[:priority]))
         expect(tkt2.priority).to(eq(params[:priority]))
         expect(tkt1.flexifield.send("#{ff_name}")).to(eq(params[:custom_fields]["#{field_name}".to_sym]))
         expect(tkt2.flexifield.send("#{ff_name}")).to(eq(params[:custom_fields]["#{field_name}".to_sym])))
      ensure
        (custom_field_dropdown.destroy
         stub_public_api)
      end
    end
    context 'ESM Cases' do
      before_all do
        # create workspaces
        create_base_workspaces
        @new_ws = create_workspaces
        @primary_ws = Account.current.workspaces.find_by(display_id: Workspace.primary_workspace_display_id)
        # seed ticket field mappings
        create_ticket_field_mapping(@account.id, { workspace_id: @new_ws.display_id })
        create_ticket_field_mapping(@account.id, { workspace_id: @primary_ws })
      end
      it 'bulk action with custom field name same as default field name' do
        # stub priority matrix
        stub_private_api
        field_name = 'priority'
        create_custom_field_dropdown(field_name, %w[P1 P2 P3])
        Account.current.clear_ticket_fields_from_cache
        tkt1 = create_ticket(status: (::Ticket::TicketField::TicketStatus::OPEN), responder_id: @agent.id)
        tkt2 = create_ticket(status: (::Ticket::TicketField::TicketStatus::OPEN), responder_id: @agent.id)
        display_ids = [tkt1.display_id, tkt2.display_id]
        params = { ids: display_ids, priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent], custom_fields: ({ "#{field_name}": 'P2' }) }
        Sidekiq::Testing.inline! { put(:update_multiple, construct_params(params)) }
        assert_response(200)
      end

      private

      def nested_field_options
        [
          { 'label' => 'Australia', 'position' => '0', 'nested_options' => [
              { 'label' => 'New South Wales',
                'position' => '0',
                'nested_options' => [{ 'label' => 'Sydney', 'position' => '0' }] },
              { 'label' => 'Queensland',
                'position' => '0',
                'nested_options' => [{ 'label' => 'Brisbane', 'position' => '0' }] }
          ] },
          { 'label' => 'USA', 'position' => '0', 'nested_options' => [
              { 'label' => 'California',
                'position' => '0',
                'nested_options' =>
                [
                  { 'label' => 'Burlingame', 'position' => '0' },
                  { 'label' => 'Los Angeles', 'position' => '0' },
              ] },
              { 'label' => 'Texas',
                'position' => '0',
                'nested_options' =>
                [
                  { 'label' => 'Houston', 'position' => '0' },
                  { 'label' => 'Dallas', 'position' => '0' }
              ] }
          ] }
        ]
      end
    end

    context '#Time entry required closure rule validation when Time entry Service is Enabled' do
      before(:each) do
        stub_private_api
        allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).and_call_original
        allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).with('advanced_time_tracking').and_return(true)
      end

      before_all do
        Config.delete_all
        create_closure_rules
      end

      after(:all) do
        destroy_closure_rules
      end
      it 'should fail update_multiple action to close tickets if there are no time entries created' do
        allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(tt_msp_empty_time_entry_count)
        multi_tickets = [create_ticket, create_ticket]
        ticket_display_ids = multi_tickets.map(&:display_id)
        params = { ids: ticket_display_ids, status: ::Ticket::TicketField::TicketStatus::CLOSED }
        Sidekiq::Testing.inline! do
          put :update_multiple, params: construct_params(params)[:params]
        end
        assert_response(207)
        result = JSON.parse(response.body)
        expect(result['errors'][0]['ids']).to eq(ticket_display_ids)
        expect(result['errors'][0]['code']).to eq('violated_closure_rules')
        multi_tickets.each do |ticket|
          expect(ticket.reload.status).not_to eq(::Ticket::TicketField::TicketStatus::CLOSED)
        end
      end

      it 'should pass update_multiple action to close tickets if there are time entries created' do
        allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(tt_msp_valid_time_entry_count)
        multi_tickets = [create_ticket, create_ticket]
        ticket_display_ids = multi_tickets.map(&:display_id)
        params = { ids: ticket_display_ids, status: ::Ticket::TicketField::TicketStatus::CLOSED }
        Sidekiq::Testing.inline! do
          put :update_multiple, params: construct_params(params)[:params]
        end
        assert_response(200)
        multi_tickets.each do |ticket|
          expect(ticket.reload.status).to eq(::Ticket::TicketField::TicketStatus::CLOSED)
        end
      end

      it 'should pass update_multiple action to resolve tickets if there are time entries created' do
        allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(tt_msp_valid_time_entry_count)
        multi_tickets = [create_ticket, create_ticket]
        ticket_display_ids = multi_tickets.map(&:display_id)
        params = { ids: ticket_display_ids, status: ::Ticket::TicketField::TicketStatus::RESOLVED }
        Sidekiq::Testing.inline! do
          put :update_multiple, params: construct_params(params)[:params]
        end
        assert_response(200)
        multi_tickets.each do |ticket|
          expect(ticket.reload.status).to eq(::Ticket::TicketField::TicketStatus::RESOLVED)
        end
      end

      it 'should fail update_multiple action to resolve tickets if there are no time entries created' do
        allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(tt_msp_empty_time_entry_count)
        multi_tickets = [create_ticket, create_ticket]
        ticket_display_ids = multi_tickets.map(&:display_id)
        params = { ids: ticket_display_ids, status: ::Ticket::TicketField::TicketStatus::RESOLVED }
        Sidekiq::Testing.inline! do
          put :update_multiple, params: construct_params(params)[:params]
        end
        assert_response(207)
        result = JSON.parse(response.body)
        expect(result['errors'][0]['ids']).to eq(ticket_display_ids)
        expect(result['errors'][0]['code']).to eq('violated_closure_rules')
        multi_tickets.each do |ticket|
          expect(ticket.reload.status).not_to eq(::Ticket::TicketField::TicketStatus::RESOLVED)
        end
      end

      private

      def create_closure_rules(workspace_id = Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
        @closure_rules = FactoryBot.build(:config,
          account_id: @account.id,
          config: {ticket: {incident: {closed: ['check_ticket_time_tracker'], resolved: ['check_ticket_time_tracker']}, service_request: {closed: [], resolved: []}}},
          config_type: ::Config::TYPES[:closure_rules_ticket],
          created_at: Time.zone.now.to_f,
          updated_at: Time.zone.now.to_f,
          workspace_id: workspace_id)
        @closure_rules.save
      end

      def destroy_closure_rules
        @closure_rules.destroy if @closure_rules
      end
    end

    context 'when account is MSP', account_mode: :msp do
      context 'when msp_client_acl is enabled' do
        before do
          @account.enable_msp_client_acl!
        end

        after do
          @account.clear_msp_client_acl!
        end

        let(:role) { create_role(privilege_list: %w[manage_tickets edit_ticket_properties]) }
        let(:global_workspace_id) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
        let(:client) { create_client }
        let(:group) { create_group(@account, { workspace_id: global_workspace_id }) }
        let!(:user) { add_agent(@account, { role: role.id, user_roles_attributes: user_role_attributes, group_id: group_id, workspace_info: workspace_info }) }
        let(:sample_ticket) { create_ticket({workspace_id: client.display_id}) }
        let(:group_id) { nil }
        let(:workspace_info) { [] }

        before do
          login_as(user)
        end

        # Shared examples for bulk ticket updates

        shared_examples 'successful update_multiple ticket' do
          before(:each) do
            stub_private_api
          end

          it 'updates ticket successfully' do
            display_ids = [sample_ticket.display_id]
            params = { ids: display_ids, priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent] }
            Sidekiq::Testing.inline! do
              put(:update_multiple, construct_params(params))
            end
            expect(response).to have_http_status(:ok)
            expect(parsed_response['success']).to eq(true)
            expect(sample_ticket.reload.priority).to eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent])
          end
        end

        shared_examples 'access denied for update_multiple update ticket' do
          it 'renders access denied for update_multiple update ticket' do
            display_ids = [sample_ticket.display_id]
            params = { ids: display_ids, priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent] }
            put(:update_multiple, construct_params(params))
            expect(response).to have_http_status(:multi_status)
            expect(parsed_response['errors'][0]['code']).to eq('access_denied')
            expect(parsed_response['errors'][0]['message']).to eq('You are not authorized to perform this action.')
          end
        end

        # Shared examples for ticket update scope behaviors
        shared_examples 'ticket update scope behaviors' do
          context 'when scope is entire_helpdesk' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }
            include_examples 'successful update_multiple ticket'
          end

          context 'when scope is specified_groups' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
            let(:sample_ticket) { create_ticket({workspace_id: client.display_id}, group) }
            let(:group_id) { group.id }

            include_examples 'successful update_multiple ticket'

            context 'when group is not assigned to the tickets' do
              let(:sample_ticket) { create_ticket({workspace_id: client.display_id}) }

              let(:workspace_info) do
                [
                  {
                    workspace_id: global_workspace_id,
                    observer_of: [],
                    member_of: [group_id],
                    roles: [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['specified_groups'], group_id: group_id }]
                  }
                ]
              end

              include_examples 'access denied for update_multiple update ticket'
            end
          end

          context 'when scope is assigned_items' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
            let(:sample_ticket) { create_ticket({workspace_id: client.display_id, responder_id: user.id}) }

            include_examples 'successful update_multiple ticket'

            context 'when responder is not assigned to the tickets' do
              let(:sample_ticket) { create_ticket({workspace_id: client.display_id, responder_id: nil}) }

              include_examples 'access denied for update_multiple update ticket'
            end
          end

          context 'when scope is member_groups' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
            let(:sample_ticket) { create_ticket({workspace_id: client.display_id}, group) }
            let(:group_id) { group.id }

            include_examples 'successful update_multiple ticket'

            context 'when group is not assigned to the tickets' do
              let(:sample_ticket) { create_ticket({workspace_id: client.display_id}) }

              include_examples 'access denied for update_multiple update ticket'
            end
          end
        end

        shared_examples 'bulk update ticket scope behaviors with access denied' do
          context 'when scope is entire_helpdesk' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

            include_examples 'access denied for update_multiple update ticket'
          end

          context 'when scope is specified_groups' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
            let(:sample_ticket) { create_ticket({workspace_id: client.display_id}, group) }
            let(:group_id) { group.id }

            include_examples 'access denied for update_multiple update ticket'
          end

          context 'when scope is assigned_items' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
            let(:sample_ticket) { create_ticket({workspace_id: client.display_id, responder_id: user.id}) }

            include_examples 'access denied for update_multiple update ticket'
          end

          context 'when scope is member_groups' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
            let(:sample_ticket) { create_ticket({workspace_id: client.display_id}, group) }
            let(:group_id) { group.id }

            include_examples 'access denied for update_multiple update ticket'
          end
        end

        describe 'Ticket Update' do
          context 'when user has access to all clients' do
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, assignment_scope: scope }
              ]
            end

            include_examples 'ticket update scope behaviors'
          end

          context 'when user has access to both specific client and all clients' do
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: client.display_id, assignment_scope: scope },
                { role_id: role.id, workspace_id: global_workspace_id, assignment_scope: scope }
              ]
            end

            include_examples 'ticket update scope behaviors'
          end

          context "when user has access only to the ticket's client" do
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: client.display_id, assignment_scope: scope }
              ]
            end

            include_examples 'ticket update scope behaviors'
          end

          context 'when user has access to a different client' do
            let(:new_client) { create_client }
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: new_client.display_id, assignment_scope: scope }
              ]
            end

            include_examples 'bulk update ticket scope behaviors with access denied'
          end
        end
      end
    end

    context 'when account mode is MSP', account_mode: :msp do
      let(:client) { create_client(state: Workspace::WORKSPACE_STATE[:active]) }
      let(:client2) { create_client(state: Workspace::WORKSPACE_STATE[:active]) }
      let(:agent_data_role1) { create_role({ name: Faker::Name.name, role_type: Role::ROLE_TYPES[:data]}) }
      let(:user_role_attributes1) do
        [
          { role_id: agent_data_role1.id, workspace_id: client.display_id }
        ]
      end
      let(:user_role_attributes2) do
        [
          { role_id: agent_data_role1.id, workspace_id: client2.display_id }
        ]
      end
      let(:agent1) { add_test_agent(@account, { role: agent_data_role1.id, user_roles_attributes: user_role_attributes1 }) }
      let(:agent2) { add_test_agent(@account, { role: agent_data_role1.id, user_roles_attributes: user_role_attributes2 }) }
      let(:ticket) { create_ticket(responder_id: nil, workspace_id: client.display_id) }
      let(:ticket2) { create_ticket(responder_id: nil, workspace_id: client2.display_id) }

      before(:each) do
        allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)
      end

      it 'should bulk update tickets if the agent is part of the client' do
        display_ids = [ticket.display_id]
        params = { ids: display_ids, responder_id: agent1.id }
        Sidekiq::Testing.inline! do
          put(:update_multiple, construct_params(params))
        end
        expect(response).to have_http_status(:ok)
        expect(ticket.reload.responder_id).to eq(agent1.id)
      end

      it 'should do partial bulk update if agent is part of the client for some of the tickets' do
        # Agent2 has access to ticket2but not ticket1
        display_ids = [ticket.display_id, ticket2.display_id]
        params = { ids: display_ids, responder_id: agent2.id }
        Sidekiq::Testing.inline! do
          put(:update_multiple, construct_params(params))
        end
        expect(response).to have_http_status(:multi_status)
        expect(ticket.reload.responder_id).to eq(nil)
        expect(ticket2.reload.responder_id).to eq(agent2.id)
        expect(parsed_response['success']).to eq('partial')
        expect(parsed_response['total_count']).to eq(2)
        expect(parsed_response['success_count']).to eq(1)
        expect(parsed_response['failed_count']).to eq(1)
        expect(parsed_response['errors'][0]['ids']).to eq([ticket.display_id])
        expect(parsed_response['errors'][0]['message']).to eq('Workspace Configurations Violated')
      end

      it 'should not bulk update tickets if the agent is not part of the client' do
        display_ids = [ticket.display_id]
        params = { ids: display_ids, responder_id: agent2.id }
        put(:update_multiple, construct_params(params))
        expect(response).to have_http_status(:multi_status)
        expect(parsed_response['success']).to eq('partial')
        expect(parsed_response['total_count']).to eq(1)
        expect(parsed_response['success_count']).to eq(0)
        expect(parsed_response['failed_count']).to eq(1)
        expect(parsed_response['errors'][0]['ids']).to eq(display_ids)
        expect(parsed_response['errors'][0]['message']).to eq('Workspace Configurations Violated')
      end
    end

    context 'when account mode is ITSM' do
      let(:workspace) { Workspace.primary_workspace }
      let(:workspace2) { create_workspace({ primary: false }) }
      let(:ticket) { create_ticket(workspace_id: workspace.display_id) }
      let(:agent1) { add_test_agent(@account, { workspace_info: [{ workspace_id: workspace2.display_id }]}) }

      it 'should not bulk update tickets if the agent is not part of the workspace' do
        display_ids = [ticket.display_id]
        params = { ids: display_ids, responder_id: agent1.id }
        put(:update_multiple, construct_params(params))
        expect(response).to have_http_status(:multi_status)
        expect(parsed_response['success']).to eq('partial')
        expect(parsed_response['total_count']).to eq(1)
        expect(parsed_response['success_count']).to eq(0)
        expect(parsed_response['failed_count']).to eq(1)
        expect(parsed_response['errors'][0]['ids']).to eq(display_ids)
        expect(parsed_response['errors'][0]['message']).to eq('Workspace Configurations Violated')
      end
    end
  end
end
