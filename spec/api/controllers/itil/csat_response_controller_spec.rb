# frozen_string_literal: true
require 'spec_helper'
Dir.glob("#{Rails.root}/api/app/controllers/itil/csat_response_controller.rb") do |file|
  require file
end
module Itil
  RSpec.describe CsatResponseController, type: :controller, v2_controller: true do
    include TicketHelper
    include ControllerTestHelper
    include UsersHelper
    include SurveysHelper
    include WorkspaceHelper
    include GroupHelper
    include ClientHelper

    let(:ticket) { create_ticket }

    before do
      setup
      allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(true))
    end
    it "show result success" do
      agent = add_agent_to_account(@account, active: true)
      login_as(agent.user)
      ticket = create_ticket
      get(:show, controller_params(id: ticket.display_id))
      assert_response(403)
    end

    describe '# show' do
      it 'should return survey response data for a ticket' do
        allow_any_instance_of(Csat::Proxy).to receive(:call).and_return(fd_response_builder(status: 200, body: { survey: {}, response: {} }))
        survey_result = create_csat_survey_result(ticket)
        get(:show, **controller_params(id: survey_result.id))
        expect(response).to have_http_status(:ok)
      end

      it 'should not return survey response data for a ticket when survey response is invalid' do
        allow_any_instance_of(Csat::Proxy).to receive(:call).and_return(fd_response_builder(status: 400))
        survey_result = create_csat_survey_result(ticket)
        get(:show, **controller_params(id: survey_result.id))
        expect(response).to have_http_status(:bad_request)
      end

      it 'should not return survey response if user does not have access to that ticket' do
        allow_any_instance_of(Csat::Proxy).to receive(:call).and_return(fd_response_builder(status: 200, body: { survey: {}, response: {} }))
        survey_result = create_csat_survey_result(ticket)
        workspace = create_workspaces
        test_role = Role.find_by(name: 'IT Agent')
        ws_info = {
          workspace_info: [
            { workspace_id: workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }] }
          ]
        }
        user = add_test_esm_agent(@account, ws_info)
        login_as(user)
        get(:show, **controller_params(id: survey_result.id))

        assert_response(403)
      end

      it 'should return survey response if user have access to that ticket' do
        allow_any_instance_of(Csat::Proxy).to receive(:call).and_return(fd_response_builder(status: 200, body: { survey: {}, response: {} }))

        test_role = Role.find_by(name: 'IT Agent')
        workspace = Workspace.primary_workspace.make_current
        ws_info = {
          workspace_info: [
            { workspace_id: workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }] }
          ]
        }
        user = add_test_esm_agent(@account, ws_info)
        login_as(user)
        ticket = create_ticket(responder_id: user.id)
        survey_result = create_csat_survey_result(ticket)
        get(:show, **controller_params(id: survey_result.id))

        assert_response(200)
      end

      it 'should not return ss survey response data for a ticket if response data is nil' do
        submit_ticket_survey(ticket)
        get(:show, **controller_params(id: ticket.survey_results.last.id))
        expect(response).to have_http_status(:ok)
        expect(parsed_response.key?('survey')).to be_falsey
      end
    end

    describe '# index' do
      it 'should not return survey response when invalid ticket is sent' do
        get(:index, **controller_params(entity_id: Time.now.to_i))
        expect(response).to have_http_status(:not_found)
      end

      it 'should not return survey response when invalid param is sent' do
        get(:index, **controller_params(entity_id: Time.now.to_i, invalid_params: 'invalid_param'))
        expect(response).to have_http_status(:bad_request)
      end

      it 'should return survey response' do
        1..3.times do
          survey_result = create_csat_survey_result(ticket)
          survey_result.rating = SurveyResult::CSAT_NPS_RATING['negative']
          survey_result.save
        end
        survey_result = ticket.survey_results.first
        survey_result.updated_at = Time.zone.now + 1.day
        survey_result.save
        survey_result = ticket.survey_results.last
        survey_result.customer_id = add_test_agent(@account).id
        survey_result.save
        get(:index, **controller_params(entity_id: ticket.display_id))
        expect(response).to have_http_status(:ok)
        expect(parsed_response['survey_results'].length).to be(2)
      end
      it 'should return survey responses for archived ticket' do
        archived_ticket = create_ticket(status: ::Ticket::TicketField::TicketStatus::CLOSED)
        3.times do
          survey_result = create_csat_survey_result(archived_ticket)
          survey_result.rating = ::SurveyResult::CSAT_NPS_RATING['negative']
          survey_result.save
        end
        survey_result = archived_ticket.survey_results.first
        survey_result.updated_at = ::Time.zone.now + 1.day
        survey_result.save
        survey_result = archived_ticket.survey_results.last
        survey_result.customer_id = add_test_agent(@account).id
        survey_result.save
        allow_any_instance_of(::Account).to receive_message_chain(:tickets, :find_by).and_return(nil)
        allow_any_instance_of(::Itil::CsatResponseController).to receive(:fetch_archived_ticket).and_return(archived_ticket)
        get(:index, **controller_params(entity_id: archived_ticket.display_id))
        expect(response).to have_http_status(:ok)
        expect(parsed_response['survey_results'].length).to be(2)
      end
    end

    context 'when account is MSP', account_mode: :msp do
      let(:role) { create_role(privilege_list: %w[manage_tickets csat_response_view]) }
      let(:global_workspace_id) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
      let(:client) { create_client }
      let(:group) { create_group(@account, { workspace_id: global_workspace_id }) }
      let!(:user) { add_agent(@account, { role: role.id, user_roles_attributes: user_role_attributes, group_id: group_id, workspace_info: workspace_info }) }
      let(:ticket) { create_ticket({workspace_id: client.display_id}) }
      let(:survey_result) { create_csat_survey_result(ticket) }
      let(:survey_results) { Array.new(3) { create_csat_survey_result(ticket) } }
      let(:group_id) { nil }
      let(:workspace_info) { [] }
      before do
        login_as(user)
        allow_any_instance_of(Csat::Proxy).to receive(:call).and_return(fd_response_builder(status: 200, body: { survey: {}, response: {} }))
      end

      context 'when msp_client_acl is enabled' do
        before do
          @account.enable_msp_client_acl!
        end

        after do
          @account.clear_msp_client_acl!
        end

        describe 'GET #show' do
          context 'when user has access to all clients' do
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: global_workspace_id, assignment_scope: scope }
              ]
            end

            context 'when scope is entire_helpdesk' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

              it 'shows survey response' do
                get(:show, **controller_params(id: survey_result.id))
                expect(response).to have_http_status(:ok)
                expect(parsed_response['ss_survey_result']['id']).to eq(survey_result.id)
              end
            end

            context 'when scope is specified_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
              let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
              let(:group_id) { group.id }

              it 'shows survey response' do
                get(:show, **controller_params(id: survey_result.id))
                expect(response).to have_http_status(:ok)
                expect(parsed_response['ss_survey_result']['id']).to eq(survey_result.id)
              end

              context 'when group is not assigned to the ticket' do
                let(:ticket) { create_ticket({workspace_id: client.display_id}) }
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

                it 'renders access denied' do
                  get(:show, **controller_params(id: survey_result.id))
                  expect(response).to have_http_status(:forbidden)
                  expect(parsed_response).to match_json_expression(request_error_pattern(:access_denied))
                end
              end
            end

            context 'when scope is assigned_items' do
              let(:ticket) { create_ticket({workspace_id: client.display_id, responder_id: user.id}) }
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }

              it 'shows survey response' do
                get(:show, **controller_params(id: survey_result.id))
                expect(response).to have_http_status(:ok)
                expect(parsed_response['ss_survey_result']['id']).to eq(survey_result.id)
              end

              context 'when responder is not assigned to the ticket' do
                let(:ticket) { create_ticket({workspace_id: client.display_id, responder_id: nil}) }

                it 'renders access denied' do
                  get(:show, **controller_params(id: survey_result.id))
                  expect(response).to have_http_status(:forbidden)
                  expect(parsed_response).to match_json_expression(request_error_pattern(:access_denied))
                end
              end
            end

            context 'when scope is member_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
              let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
              let(:group_id) { group.id }

              it 'shows survey response' do
                get(:show, **controller_params(id: survey_result.id))
                expect(response).to have_http_status(:ok)
                expect(parsed_response['ss_survey_result']['id']).to eq(survey_result.id)
              end

              context 'when group is not assigned to the ticket' do
                let(:ticket) { create_ticket({workspace_id: client.display_id}) }

                it 'renders access denied' do
                  get(:show, **controller_params(id: survey_result.id))
                  expect(response).to have_http_status(:forbidden)
                  expect(parsed_response).to match_json_expression(request_error_pattern(:access_denied))
                end
              end
            end
          end

          context 'when user has access to both specific client and all clients' do
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: client.display_id, assignment_scope: scope },
                { role_id: role.id, workspace_id: global_workspace_id, assignment_scope: scope }
              ]
            end

            context 'when scope is entire_helpdesk' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

              it 'shows survey response' do
                get(:show, **controller_params(id: survey_result.id))
                expect(response).to have_http_status(:ok)
                expect(parsed_response['ss_survey_result']['id']).to eq(survey_result.id)
              end
            end

            context 'when scope is specified_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
              let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
              let(:group_id) { group.id }

              it 'shows survey response' do
                get(:show, **controller_params(id: survey_result.id))
                expect(response).to have_http_status(:ok)
                expect(parsed_response['ss_survey_result']['id']).to eq(survey_result.id)
              end

              context 'when group is not assigned to the ticket' do
                let(:ticket) { create_ticket({workspace_id: client.display_id}) }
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

                it 'renders access denied' do
                  get(:show, **controller_params(id: survey_result.id))
                  expect(response).to have_http_status(:forbidden)
                  expect(parsed_response).to match_json_expression(request_error_pattern(:access_denied))
                end
              end
            end

            context 'when scope is assigned_items' do
              let(:ticket) { create_ticket({workspace_id: client.display_id, responder_id: user.id}) }
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }

              it 'shows survey response' do
                get(:show, **controller_params(id: survey_result.id))
                expect(response).to have_http_status(:ok)
                expect(parsed_response['ss_survey_result']['id']).to eq(survey_result.id)
              end

              context 'when responder is not assigned to the ticket' do
                let(:ticket) { create_ticket({workspace_id: client.display_id, responder_id: nil}) }

                it 'renders access denied' do
                  get(:show, **controller_params(id: survey_result.id))
                  expect(response).to have_http_status(:forbidden)
                  expect(parsed_response).to match_json_expression(request_error_pattern(:access_denied))
                end
              end
            end

            context 'when scope is member_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
              let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
              let(:group_id) { group.id }

              it 'shows survey response' do
                get(:show, **controller_params(id: survey_result.id))
                expect(response).to have_http_status(:ok)
                expect(parsed_response['ss_survey_result']['id']).to eq(survey_result.id)
              end

              context 'when group is not assigned to the ticket' do
                let(:ticket) { create_ticket({workspace_id: client.display_id}) }

                it 'renders access denied' do
                  get(:show, **controller_params(id: survey_result.id))
                  expect(response).to have_http_status(:forbidden)
                  expect(parsed_response).to match_json_expression(request_error_pattern(:access_denied))
                end
              end
            end
          end

          context "when user has access only to the ticket's client" do
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: client.display_id, assignment_scope: scope }
              ]
            end

            context 'when scope is entire_helpdesk' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

              it 'shows survey response' do
                get(:show, **controller_params(id: survey_result.id))
                expect(response).to have_http_status(:ok)
                expect(parsed_response['ss_survey_result']['id']).to eq(survey_result.id)
              end
            end

            context 'when scope is specified_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
              let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
              let(:group_id) { group.id }

              it 'shows survey response' do
                get(:show, **controller_params(id: survey_result.id))
                expect(response).to have_http_status(:ok)
                expect(parsed_response['ss_survey_result']['id']).to eq(survey_result.id)
              end

              context 'when group is not assigned to the ticket' do
                let(:ticket) { create_ticket({workspace_id: client.display_id}) }
                let(:workspace_info) do
                  [
                    {
                      workspace_id: client.display_id,
                      observer_of: [],
                      member_of: [group_id],
                      roles: [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['specified_groups'], group_id: group_id }]
                    }
                  ]
                end

                it 'renders access denied' do
                  get(:show, **controller_params(id: survey_result.id))
                  expect(response).to have_http_status(:forbidden)
                  expect(parsed_response).to match_json_expression(request_error_pattern(:access_denied))
                end
              end
            end

            context 'when scope is assigned_items' do
              let(:ticket) { create_ticket({workspace_id: client.display_id, responder_id: user.id}) }
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }

              it 'shows survey response' do
                get(:show, **controller_params(id: survey_result.id))
                expect(response).to have_http_status(:ok)
                expect(parsed_response['ss_survey_result']['id']).to eq(survey_result.id)
              end

              context 'when responder is not assigned to the ticket' do
                let(:ticket) { create_ticket({workspace_id: client.display_id, responder_id: nil}) }

                it 'renders access denied' do
                  get(:show, **controller_params(id: survey_result.id))
                  expect(response).to have_http_status(:forbidden)
                  expect(parsed_response).to match_json_expression(request_error_pattern(:access_denied))
                end
              end
            end

            context 'when scope is member_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
              let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
              let(:group_id) { group.id }

              it 'shows survey response' do
                get(:show, **controller_params(id: survey_result.id))
                expect(response).to have_http_status(:ok)
                expect(parsed_response['ss_survey_result']['id']).to eq(survey_result.id)
              end

              context 'when group is not assigned to the ticket' do
                let(:ticket) { create_ticket({workspace_id: client.display_id}) }

                it 'renders access denied' do
                  get(:show, **controller_params(id: survey_result.id))
                  expect(response).to have_http_status(:forbidden)
                  expect(parsed_response).to match_json_expression(request_error_pattern(:access_denied))
                end
              end
            end
          end

          context 'when user has access to a different client' do
            let(:new_client) { create_client }
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: new_client.display_id, assignment_scope: scope }
              ]
            end

            context 'when scope is entire_helpdesk' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

              it 'renders access denied' do
                get(:show, **controller_params(id: survey_result.id))
                expect(response).to have_http_status(:forbidden)
                expect(parsed_response).to match_json_expression(request_error_pattern(:access_denied))
              end
            end

            context 'when scope is specified_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
              let(:group_id) { group.id }

              it 'renders access denied' do
                get(:show, **controller_params(id: survey_result.id))
                expect(response).to have_http_status(:forbidden)
                expect(parsed_response).to match_json_expression(request_error_pattern(:access_denied))
              end
            end

            context 'when scope is assigned_items' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }

              it 'renders access denied' do
                get(:show, **controller_params(id: survey_result.id))
                expect(response).to have_http_status(:forbidden)
                expect(parsed_response).to match_json_expression(request_error_pattern(:access_denied))
              end
            end

            context 'when scope is member_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
              let(:group_id) { group.id }

              it 'renders access denied' do
                get(:show, **controller_params(id: survey_result.id))
                expect(response).to have_http_status(:forbidden)
                expect(parsed_response).to match_json_expression(request_error_pattern(:access_denied))
              end
            end
          end
        end
      end
    end
  end
end
