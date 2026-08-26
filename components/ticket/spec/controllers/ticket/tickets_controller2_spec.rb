# frozen_string_literal: true
require_relative '../../spec_helper'
require_relative '../../../../offboarding/spec/offboarding_helper'
require Rails.root.join('components/cmdb/spec/helpers/cmdb/product_helper.rb')

RSpec.describe Ticket::TicketsController, type: :controller, v2_controller: true do
  routes { Ticket::Engine.routes }
  include JsonPattern
  include TicketHelper
  include TestCaseMethods
  include ConversationsTestHelper
  include ControllerTestHelper
  include EmployeeOnboardingHelper
  include OffboardingHelper
  include Ticket::TicketsTestHelper
  include Ticket::TicketFieldsTestHelper
  include Ticket::TicketFieldsSpecHelper
  include Ticket::TicketsPrivateApiHelper
  include GroupHelper
  include WorkspaceHelper
  include UsersHelper
  include RolesHelper
  include Itil::ChangeHelper
  include Itil::ProblemHelper
  include Cmdb::CmdbTestHelper
  include Ticket::RequestedItemsTestHelper
  include Cmdb::ProductHelper
  include SurveysHelper
  include WorkspacesHelper
  include AutomationsHelper
  include WorkloadHelper
  include AccountHelper
  # include Ticket::WorkspaceHelper
  include Ticket::ChangeAssociationHelper
  include Redis::RedisKeys
  include Ticket::ArchivalHelper
  include Itil::ModulesAssociationHelper
  include Itil::ItilModuleHelper
  include ConfigHelper
  include Itil::ApprovalsMicroserviceHelper
  include AttachmentHelper
  include TimeTrackingServiceHelper
  include ClientHelper

  before { setup }

  def wrap_cname(params)
    { ticket: params }
  end

  describe '#Move Workspace' do
    before(:each) do
      stub_private_api
    end
    before_all do
      @account.features.priority_matrix.destroy
    end

    it 'should not move workspace when user does not have access' do
      enable_move_ws_checks

      allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
      multi_tickets = tickets(50)
      ticket_display_ids = []
      multi_tickets.each do |tic|
        tic.update(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        ticket_display_ids << tic.display_id
      end
      allow(User).to receive(:current).and_return(User.new())
      allow(User.current).to receive(:privilege?).with(:edit_ticket_properties, anything).and_return(false)
      allow(User.current).to receive(:privilege?).with(:move_tickets, anything).and_return(false)
      Sidekiq::Testing.inline! do
        put :move_workspace, params: construct_params({ ids: ticket_display_ids, workspace_id: Workspace.primary_workspace_display_id })[:params]
      end
      assert_response 207
    ensure
      disable_move_ws_checks
    end
  end

  describe '#Assign multiple' do
    before(:each) do
      stub_private_api
    end

    it 'should perform bulk assign for agent with access' do
      multi_tickets = tickets(50)
      ticket_display_ids = multi_tickets.map(&:display_id)
      ticket_workspace_ids = multi_tickets.map(&:workspace_id)
      role = create_role( { name: Faker::Name.name, privilege_list: %w(manage_tickets 0 edit_ticket_properties)})
      restricted_agent = add_agent(@account, name: Faker::Name.name, active: 1, role_ids: [role.id])
      ticket_workspace_ids.uniq.each do |workspace|
        wrkspace = @account.workspaces.create({display_id: workspace, name: Faker::Name.name, state: 1, template_type: Workspace::TEMPLATE_TYPE[:hr]})
        restricted_agent.workspace_privileges.create(workspace_id: wrkspace.display_id)
      end
      @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_agent.single_access_token, 'X')
      Sidekiq::Testing.inline! do
        put :assign_multiple, construct_params({ids: ticket_display_ids, responder_id: restricted_agent.id})
      end
      assert_response 204
      multi_tickets.each do |ticket|
        assert Helpdesk::Ticket.find_by(display_id: ticket.display_id).responder_id == restricted_agent.id
      end
    end

    it 'should perform bulk assign when agent alone' do
      multi_tickets = tickets(50)
      ticket_display_ids = multi_tickets.map(&:display_id)
      ticket_workspace_ids = multi_tickets.map(&:workspace_id)
      ticket_workspace_ids.uniq.each do |workspace|
        wrkspace = @account.workspaces.create({display_id: workspace, name: Faker::Name.name, state: 1, template_type: Workspace::TEMPLATE_TYPE[:hr]})
        @agent.workspace_privileges.create(workspace_id: wrkspace.display_id)
      end
      Sidekiq::Testing.inline! do
        put :assign_multiple, construct_params({ids: ticket_display_ids, responder_id: @agent.id})
      end
      assert_response 204
      multi_tickets.each do |ticket|
        assert Helpdesk::Ticket.find_by(display_id: ticket.display_id).responder_id == @agent.id
      end
    end

  end

  describe '#Pickup' do
    before(:each) do
      stub_private_api
    end
    it 'should assign tickets' do
      multi_tickets = tickets(50)
      ticket_display_ids = multi_tickets.map(&:display_id)
      ticket_workspace_ids = multi_tickets.map(&:workspace_id)
      ticket_workspace_ids.uniq.each do |workspace|
        wrkspace = @account.workspaces.create({display_id: workspace, name: Faker::Name.name, state: 1, template_type: Workspace::TEMPLATE_TYPE[:hr]})
        @agent.workspace_privileges.create(workspace_id: wrkspace.display_id)
      end
      Sidekiq::Testing.inline! do
        put :pick_up, construct_params({ids: ticket_display_ids})
      end
      assert_response 204
      multi_tickets.each do |ticket|
        assert Helpdesk::Ticket.find_by(display_id: ticket.display_id).responder_id == @agent.id
      end
    end
    it 'should assign tickets when business rule is success' do
      group = create_group_with_agents(@account, name: Faker::Lorem.characters(number: 7), description: Faker::Lorem.paragraph, agent_list: [@agent.id])
      multi_tickets = tickets(50)
      ticket_display_ids = []
      ticket_workspace_ids = []
      multi_tickets.each do |tic|
        tic.update(group_id: group.id)
        ticket_display_ids << tic.display_id
        ticket_workspace_ids << tic.workspace_id
      end
      ticket_workspace_ids.uniq.each do |workspace|
        wrkspace = @account.workspaces.create({display_id: workspace, name: Faker::Name.name, state: 1, template_type: Workspace::TEMPLATE_TYPE[:hr]})
        @agent.workspace_privileges.create(workspace_id: wrkspace.display_id)
      end
      create_business_rule
      Sidekiq::Testing.inline! do
        put :pick_up, construct_params({ids: ticket_display_ids})
      end
      assert_response 204
      multi_tickets.each do |ticket|
        assert Helpdesk::Ticket.find_by(display_id: ticket.display_id).responder_id == @agent.id
      end
    ensure
      destroy_business_rule
      group.destroy
    end
  end

  describe '#Ticket list enhancements' do
    describe '#Spam and unspam' do
      before(:each) do
        stub_private_api
      end

      it 'should spam tickets' do
        multi_tickets = tickets(50)
        system_user = add_new_user(@account, { user_role: 1 } )
        ticket_with_system_user = create_ticket({ requester_id: system_user.id })
        ticket_display_ids = []
        multi_tickets.each do |tic|
          tic.update(spam: false)
          ticket_display_ids << tic.display_id
        end
        ticket_display_ids << ticket_with_system_user.display_id
        Sidekiq::Testing.inline! do
          post :spam_multiple, construct_params({ids: ticket_display_ids, version: 'private'})
        end
        assert_response 200
        multi_tickets.each do |tic|
          assert Helpdesk::Ticket.find_by(display_id: tic.display_id).spam == true
        end
        expect(JSON.parse(response.body)['meta']['requester_ids'].size).to eq(50)
      end

      it 'should not unspam mulitple for unauthorized agent' do
        multi_tickets = tickets(50)
        ticket_display_ids = []
        multi_tickets.each do |tic|
          tic.update(spam: false)
          ticket_display_ids << tic.display_id
        end
        role = create_role( { name: Faker::Name.name, privilege_list: %w(manage_tickets 0 edit_ticket_properties)})
        group_role_arr = [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'] }]
        restricted_agent = add_agent(@account, name: Faker::Name.name, active: 1, user_roles_attributes: group_role_arr)
        @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_agent.single_access_token, 'X')
        Sidekiq::Testing.inline! do
          post :unspam_multiple, construct_params({ids: ticket_display_ids, version: 'private'})
        end
        assert_response 207
        result = JSON.parse(response.body)
        assert result['errors'][0]['ids'] == ticket_display_ids
      end

      it 'should not unspam mulitple for unauthorized tickets' do
        multi_tickets = tickets(50)
        ticket_display_ids = []
        multi_tickets.each do |tic|
          tic.update(spam: false)
          ticket_display_ids << tic.display_id
        end
        role = create_role( { name: Faker::Name.name, privilege_list: %w(manage_tickets 0 edit_ticket_properties)})
        role_arr = [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'] }]
        restricted_agent = add_agent(@account, name: Faker::Name.name, active: 1, user_roles_attributes: role_arr)
        @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(restricted_agent.single_access_token, 'X')
        Sidekiq::Testing.inline! do
          post :unspam_multiple, construct_params({ids: ticket_display_ids, version: 'private'})
        end
        assert_response 207
        result = JSON.parse(response.body)
        assert result['errors'][0]['ids'] == ticket_display_ids
        assert result['errors'][0]['code'] == 'access_denied'
      end
    end
  end

  describe '#Delete Forever' do
    before(:each) do
      stub_private_api
    end
    it 'should delete the tickets forever' do
      multi_tickets = tickets(50)
      ticket_display_ids = []
      multi_tickets.each do |tic|
        tic.update(deleted: true)
        ticket_display_ids << tic.display_id
      end
      Sidekiq::Testing.inline! do
        delete :delete_forever, controller_params(ids: ticket_display_ids.join(','))
      end
      expect(response).to have_http_status(204)
      multi_tickets.each do |ticket|
        assert Helpdesk::Ticket.find_by(display_id: ticket.display_id) == nil
      end
    end
  end

  context 'when account is MSP', account_mode: :msp do
    let(:role) { create_role(privilege_list: %w[manage_tickets csat_response_view]) }
    let(:global_workspace_id) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
    let(:client) { create_client }
    let(:group) { create_group(@account, { workspace_id: global_workspace_id }) }
    let!(:user) { add_agent(@account, { role: role.id, user_roles_attributes: user_role_attributes, group_id: group_id, workspace_info: workspace_info }) }
    let(:ticket) { create_ticket({workspace_id: client.display_id}) }
    let(:survey_results) { Array.new(3) { create_csat_survey_result(ticket, contact: add_new_user(@account)) } }
    let(:group_id) { nil }
    let(:workspace_info) { [] }
    before do
      login_as(user)
      stub_private_api
    end
    describe '#show' do
      context 'when msp_client_acl is enabled' do
        before do
          @account.enable_msp_client_acl!
        end

        after do
          @account.clear_msp_client_acl!
        end

        context 'when ticket has survey responses' do
          let!(:survey_results) { Array.new(2) { create_csat_survey_result(ticket, contact: add_new_user(@account)) } }
          before do
            # Stubbing the check_privilege and after_load_object methods to return true since the scope of these tests are to assert privileges for survey responses
            allow_any_instance_of(described_class).to receive(:check_privilege).and_return(true)
            allow_any_instance_of(described_class).to receive(:after_load_object).and_return(true)
            allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(true))
            allow_any_instance_of(Csat::Proxy).to receive(:call).and_return(fd_response_builder(status: 200, body: { survey: {}, response: {} }))
          end

          context 'when user has access to all clients' do
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: global_workspace_id, assignment_scope: scope },
              ]
            end

            context 'when scope is entire_helpdesk' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

              it 'should show survey responses' do
                get :show, params: controller_params({ id: ticket.display_id, include: 'feedback' })[:params]
                expect(response).to have_http_status(:ok)
                expect(parsed_response['ticket']['survey_results']).to be_a(Hash)
                expect(parsed_response['ticket']['survey_results']).to include('id', 'score')
                expect(parsed_response['ticket']['csat_response_count']).to eq(survey_results.length)
              end
            end

            context 'when scope is specified_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
              let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
              let(:group_id) { group.id }

              it 'should show survey responses' do
                get :show, params: controller_params({ id: ticket.display_id, include: 'feedback' })[:params]
                expect(response).to have_http_status(:ok)
                expect(parsed_response['ticket']['survey_results']).to be_a(Hash)
                expect(parsed_response['ticket']['survey_results']).to include('id', 'score')
                expect(parsed_response['ticket']['csat_response_count']).to eq(survey_results.length)
              end

              context 'when group is not assigned to the ticket' do
                let(:ticket) { create_ticket({workspace_id: client.display_id}) }

                it 'should show empty survey responses' do
                  get :show, params: controller_params({ id: ticket.display_id, include: 'feedback' })[:params]
                  expect(response).to have_http_status(:ok)
                  expect(parsed_response['ticket']['survey_results']).to be_nil
                  expect(parsed_response['ticket']['csat_response_count']).to be_zero
                end
              end
            end

            context 'when scope is assigned_items' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
              let(:ticket) { create_ticket({workspace_id: client.display_id, responder_id: user.id}) }

              it 'should show survey responses' do
                get :show, params: controller_params({ id: ticket.display_id, include: 'feedback' })[:params]
                expect(response).to have_http_status(:ok)
                expect(parsed_response['ticket']['survey_results']).to be_a(Hash)
                expect(parsed_response['ticket']['survey_results']).to include('id', 'score')
                expect(parsed_response['ticket']['csat_response_count']).to eq(survey_results.length)
              end

              context 'when responder is not assigned to the ticket' do
                let(:ticket) { create_ticket({workspace_id: client.display_id, responder_id: nil}) }

                it 'should show empty survey responses' do
                  get :show, params: controller_params({ id: ticket.display_id, include: 'feedback' })[:params]
                  expect(response).to have_http_status(:ok)
                  expect(parsed_response['ticket']['survey_results']).to be_nil
                  expect(parsed_response['ticket']['csat_response_count']).to be_zero
                end
              end
            end

            context 'when scope is member_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
              let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
              let(:group_id) { group.id }

              it 'should show survey responses' do
                get :show, params: controller_params({ id: ticket.display_id, include: 'feedback' })[:params]
                expect(response).to have_http_status(:ok)
                expect(parsed_response['ticket']['survey_results']).to be_a(Hash)
                expect(parsed_response['ticket']['survey_results']).to include('id', 'score')
                expect(parsed_response['ticket']['csat_response_count']).to eq(survey_results.length)
              end

              context 'when group is not assigned to the ticket' do
                let(:ticket) { create_ticket({workspace_id: client.display_id}) }

                it 'should show empty survey responses' do
                  get :show, params: controller_params({ id: ticket.display_id, include: 'feedback' })[:params]
                  expect(response).to have_http_status(:ok)
                  expect(parsed_response['ticket']['survey_results']).to be_nil
                  expect(parsed_response['ticket']['csat_response_count']).to be_zero
                end
              end
            end
          end

          context 'when user has access to both specific client and all clients' do
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: client.display_id, assignment_scope: scope },
                { role_id: role.id, workspace_id: global_workspace_id, assignment_scope: scope },
              ]
            end

            context 'when scope is entire_helpdesk' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

              it 'should show survey responses' do
                get :show, params: controller_params({ id: ticket.display_id, include: 'feedback' })[:params]
                expect(response).to have_http_status(:ok)
                expect(parsed_response['ticket']['survey_results']).to be_a(Hash)
                expect(parsed_response['ticket']['survey_results']).to include('id', 'score')
                expect(parsed_response['ticket']['csat_response_count']).to eq(survey_results.length)
              end
            end

            context 'when scope is specified_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
              let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
              let(:group_id) { group.id }

              it 'should show survey responses' do
                get :show, params: controller_params({ id: ticket.display_id, include: 'feedback' })[:params]
                expect(response).to have_http_status(:ok)
                expect(parsed_response['ticket']['survey_results']).to be_a(Hash)
                expect(parsed_response['ticket']['survey_results']).to include('id', 'score')
                expect(parsed_response['ticket']['csat_response_count']).to eq(survey_results.length)
              end

              context 'when group is not assigned to the ticket' do
                let(:ticket) { create_ticket({workspace_id: client.display_id}) }

                it 'should show empty survey responses' do
                  get :show, params: controller_params({ id: ticket.display_id, include: 'feedback' })[:params]
                  expect(response).to have_http_status(:ok)
                  expect(parsed_response['ticket']['survey_results']).to be_nil
                  expect(parsed_response['ticket']['csat_response_count']).to be_zero
                end
              end
            end

            context 'when scope is assigned_items' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
              let(:ticket) { create_ticket({workspace_id: client.display_id, responder_id: user.id}) }

              it 'should show survey responses' do
                get :show, params: controller_params({ id: ticket.display_id, include: 'feedback' })[:params]
                expect(response).to have_http_status(:ok)
                expect(parsed_response['ticket']['survey_results']).to be_a(Hash)
                expect(parsed_response['ticket']['survey_results']).to include('id', 'score')
                expect(parsed_response['ticket']['csat_response_count']).to eq(survey_results.length)
              end

              context 'when responder is not assigned to the ticket' do
                let(:ticket) { create_ticket({workspace_id: client.display_id, responder_id: nil}) }

                it 'should show empty survey responses' do
                  get :show, params: controller_params({ id: ticket.display_id, include: 'feedback' })[:params]
                  expect(response).to have_http_status(:ok)
                  expect(parsed_response['ticket']['survey_results']).to be_nil
                  expect(parsed_response['ticket']['csat_response_count']).to be_zero
                end
              end
            end

            context 'when scope is member_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
              let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
              let(:group_id) { group.id }

              it 'should show survey responses' do
                get :show, params: controller_params({ id: ticket.display_id, include: 'feedback' })[:params]
                expect(response).to have_http_status(:ok)
                expect(parsed_response['ticket']['survey_results']).to be_a(Hash)
                expect(parsed_response['ticket']['survey_results']).to include('id', 'score')
                expect(parsed_response['ticket']['csat_response_count']).to eq(survey_results.length)
              end

              context 'when group is not assigned to the ticket' do
                let(:ticket) { create_ticket({workspace_id: client.display_id}) }

                it 'should show empty survey responses' do
                  get :show, params: controller_params({ id: ticket.display_id, include: 'feedback' })[:params]
                  expect(response).to have_http_status(:ok)
                  expect(parsed_response['ticket']['survey_results']).to be_nil
                  expect(parsed_response['ticket']['csat_response_count']).to be_zero
                end
              end
            end
          end

          context "when user has access only to the ticket's client" do
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: client.display_id, assignment_scope: scope },
              ]
            end

            context 'when scope is entire_helpdesk' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

              it 'should show survey responses' do
                get :show, params: controller_params({ id: ticket.display_id, include: 'feedback' })[:params]
                expect(response).to have_http_status(:ok)
                expect(parsed_response['ticket']['survey_results']).to be_a(Hash)
                expect(parsed_response['ticket']['survey_results']).to include('id', 'score')
                expect(parsed_response['ticket']['csat_response_count']).to eq(survey_results.length)
              end
            end

            context 'when scope is specified_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
              let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
              let(:group_id) { group.id }

              it 'should show survey responses' do
                get :show, params: controller_params({ id: ticket.display_id, include: 'feedback' })[:params]
                expect(response).to have_http_status(:ok)
                expect(parsed_response['ticket']['survey_results']).to be_a(Hash)
                expect(parsed_response['ticket']['survey_results']).to include('id', 'score')
                expect(parsed_response['ticket']['csat_response_count']).to eq(survey_results.length)
              end

              context 'when group is not assigned to the ticket' do
                let(:ticket) { create_ticket({workspace_id: client.display_id}) }

                it 'should show empty survey responses' do
                  get :show, params: controller_params({ id: ticket.display_id, include: 'feedback' })[:params]
                  expect(response).to have_http_status(:ok)
                  expect(parsed_response['ticket']['survey_results']).to be_nil
                  expect(parsed_response['ticket']['csat_response_count']).to be_zero
                end
              end
            end

            context 'when scope is assigned_items' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
              let(:ticket) { create_ticket({workspace_id: client.display_id, responder_id: user.id}) }

              it 'should show survey responses' do
                get :show, params: controller_params({ id: ticket.display_id, include: 'feedback' })[:params]
                expect(response).to have_http_status(:ok)
                expect(parsed_response['ticket']['survey_results']).to be_a(Hash)
                expect(parsed_response['ticket']['survey_results']).to include('id', 'score')
                expect(parsed_response['ticket']['csat_response_count']).to eq(survey_results.length)
              end

              context 'when responder is not assigned to the ticket' do
                let(:ticket) { create_ticket({workspace_id: client.display_id, responder_id: nil}) }

                it 'should show empty survey responses' do
                  get :show, params: controller_params({ id: ticket.display_id, include: 'feedback' })[:params]
                  expect(response).to have_http_status(:ok)
                  expect(parsed_response['ticket']['survey_results']).to be_nil
                  expect(parsed_response['ticket']['csat_response_count']).to be_zero
                end
              end
            end

            context 'when scope is member_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
              let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
              let(:group_id) { group.id }

              it 'should show survey responses' do
                get :show, params: controller_params({ id: ticket.display_id, include: 'feedback' })[:params]
                expect(response).to have_http_status(:ok)
                expect(parsed_response['ticket']['survey_results']).to be_a(Hash)
                expect(parsed_response['ticket']['survey_results']).to include('id', 'score')
                expect(parsed_response['ticket']['csat_response_count']).to eq(survey_results.length)
              end

              context 'when group is not assigned to the ticket' do
                let(:ticket) { create_ticket({workspace_id: client.display_id}) }

                it 'should show empty survey responses' do
                  get :show, params: controller_params({ id: ticket.display_id, include: 'feedback' })[:params]
                  expect(response).to have_http_status(:ok)
                  expect(parsed_response['ticket']['survey_results']).to be_nil
                  expect(parsed_response['ticket']['csat_response_count']).to be_zero
                end
              end
            end
          end

          context 'when user has access to a different client' do
            let(:new_client) { create_client }
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: new_client.display_id, assignment_scope: scope },
              ]
            end

            context 'when scope is entire_helpdesk' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

              it 'should show empty survey responses' do
                get :show, params: controller_params({ id: ticket.display_id, include: 'feedback' })[:params]
                expect(response).to have_http_status(:ok)
                expect(parsed_response['ticket']['survey_results']).to be_nil
                expect(parsed_response['ticket']['csat_response_count']).to be_zero
              end
            end

            context 'when scope is specified_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
              let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
              let(:group_id) { group.id }

              it 'should show empty survey responses' do
                get :show, params: controller_params({ id: ticket.display_id, include: 'feedback' })[:params]
                expect(response).to have_http_status(:ok)
                expect(parsed_response['ticket']['survey_results']).to be_nil
                expect(parsed_response['ticket']['csat_response_count']).to be_zero
              end
            end

            context 'when scope is assigned_items' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
              let(:ticket) { create_ticket({workspace_id: client.display_id, responder_id: user.id}) }

              it 'should show empty survey responses' do
                get :show, params: controller_params({ id: ticket.display_id, include: 'feedback' })[:params]
                expect(response).to have_http_status(:ok)
                expect(parsed_response['ticket']['survey_results']).to be_nil
                expect(parsed_response['ticket']['csat_response_count']).to be_zero
              end
            end

            context 'when scope is member_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
              let(:ticket) { create_ticket({workspace_id: client.display_id}, group) }
              let(:group_id) { group.id }

              it 'should show empty survey responses' do
                get :show, params: controller_params({ id: ticket.display_id, include: 'feedback' })[:params]
                expect(response).to have_http_status(:ok)
                expect(parsed_response['ticket']['survey_results']).to be_nil
                expect(parsed_response['ticket']['csat_response_count']).to be_zero
              end
            end
          end
        end
      end

      context 'when msp_client_acl is disabled' do
        context 'when ticket has survey responses' do
          let!(:survey_results) { Array.new(2) { create_csat_survey_result(ticket, contact: add_new_user(@account)) } }
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: global_workspace_id, assignment_scope: User::TOKEN_MAPPING_BY_KEY[:gl] }
            ]
          end
          before do
            # Stubbing the check_privilege and after_load_object methods to return true since the scope of these tests are to assert privileges for survey responses
            allow_any_instance_of(described_class).to receive(:check_privilege).and_return(true)
            allow_any_instance_of(described_class).to receive(:after_load_object).and_return(true)
            allow_any_instance_of(Account).to(receive(:csat_survey_serv?).and_return(true))
            allow_any_instance_of(Csat::Proxy).to receive(:call).and_return(fd_response_builder(status: 200, body: { survey: {}, response: {} }))
          end

          it 'should show survey responses' do
            get :show, params: controller_params({ id: ticket.display_id, include: 'feedback' })[:params]
            expect(response).to have_http_status(:ok)
            expect(parsed_response['ticket']['survey_results']).to be_a(Hash)
            expect(parsed_response['ticket']['survey_results']).to include('id', 'score')
            expect(parsed_response['ticket']['csat_response_count']).to eq(survey_results.length)
          end
        end
      end
    end
  end

  describe 'when Time Tracking Service is enabled', account_mode: :msp do
    let(:closure_rules_config) do
      {
        ticket: {
          incident: { closed: ['check_ticket_time_tracker'], resolved: ['check_ticket_time_tracker'] },
          service_request: { closed: [], resolved: [] }
        }
      }
    end

    before(:each) do
      stub_private_api
      allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).and_call_original
      allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).with('advanced_time_tracking').and_return(true)
      allow_any_instance_of(Account).to receive(:advanced_time_tracking?).and_return(true)
      allow(WorkspaceStrategies::Scoper::ClosureRules).to receive(:new).and_call_original
      allow(WorkspaceStrategies::Scoper::ClosureRules).to receive(:new).with(mod: :closure_rules, workspace: anything, config_type: 'ticket').and_return(double(call: closure_rules_config))
    end

    before_all do
      Config.delete_all
      create_closure_rules(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    end

    after(:all) do
      destroy_closure_rules
    end

    context '#close_multiple' do
      it 'should not bulk close tickets when closure rules violated' do
        allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(tt_msp_empty_time_entry_count)
        test_ticket1, test_ticket2 = create_ticket(workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID), create_ticket(workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
        Sidekiq::Testing.inline! do
          post :close_multiple, params: construct_params({ids: [test_ticket1.display_id, test_ticket2.display_id], disable_notification: true})[:params]
        end
        assert_response(207)
        result = JSON.parse(response.body)
        assert result['errors'][0]['ids'] == [test_ticket1.display_id, test_ticket2.display_id]
        assert result['errors'][0]['code'] == 'violated_closure_rules'
        expect(test_ticket1.reload.status).not_to eq(::Ticket::TicketField::TicketStatus::CLOSED)
        expect(test_ticket2.reload.status).not_to eq(::Ticket::TicketField::TicketStatus::CLOSED)
      end

      it 'should bulk close tickets when closure rules are satisified' do
        allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(tt_msp_valid_time_entry_count)
        test_ticket1, test_ticket2 = create_ticket(workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID), create_ticket(workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
        Sidekiq::Testing.inline! do
          post :close_multiple, params: construct_params({ids: [test_ticket1.display_id, test_ticket2.display_id], disable_notification: true})[:params]
        end
        assert_response(204)
        expect(test_ticket1.reload.status).to eq(::Ticket::TicketField::TicketStatus::CLOSED)
        expect(test_ticket2.reload.status).to eq(::Ticket::TicketField::TicketStatus::CLOSED)
      end
    end

    context '#close single ticket using update action' do
      it 'should not close ticket when there are no time entries created' do
        allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(tt_msp_empty_time_entry_count)
        test_ticket = create_ticket(workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
        put :update, construct_params({id: test_ticket.display_id}, {status: ::Ticket::TicketField::TicketStatus::CLOSED})
        assert_response(400)
        result = JSON.parse(response.body)
        assert result['errors'][0]['field'] == 'closure_rules'
        expect(test_ticket.reload.status).not_to eq(::Ticket::TicketField::TicketStatus::CLOSED)
      end

      it 'should close ticket when there are time entries present' do
        allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(tt_msp_valid_time_entry_count)
        test_ticket = create_ticket(workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
        put :update, construct_params({id: test_ticket.display_id}, {status: ::Ticket::TicketField::TicketStatus::CLOSED})
        assert_response(200)
        expect(test_ticket.reload.status).to eq(::Ticket::TicketField::TicketStatus::CLOSED)
      end
    end

    context '#when time entry service is down' do
      it 'should not close ticket when time entry service is down' do
        allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_raise(StandardError.new('Internal Server Error'))
        test_ticket = create_ticket(workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
        put :update, construct_params({id: test_ticket.display_id}, {status: ::Ticket::TicketField::TicketStatus::CLOSED})
        assert_response(400)
        expect(test_ticket.reload.status).not_to eq(::Ticket::TicketField::TicketStatus::CLOSED)
      end

      it 'should not close ticket when time entry service is down and returns no response' do
        allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return(nil)
        test_ticket = create_ticket(workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
        put :update, construct_params({id: test_ticket.display_id}, {status: ::Ticket::TicketField::TicketStatus::CLOSED})
        assert_response(400)
        expect(test_ticket.reload.status).not_to eq(::Ticket::TicketField::TicketStatus::CLOSED)
      end
    end
  end

  context 'when account is MSP - Ticket show/update actions', account_mode: :msp do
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
      let!(:user) { add_agent(@account, { role: role.id, user_roles_attributes: user_role_attributes, group_id: group.id, workspace_info: workspace_info }) }
      let(:requester) { add_new_user(@account, { workspace_id: client.display_id }) }
      let(:sample_ticket) { create_ticket({ workspace_id: client.display_id, requester_id: requester.id }) }
      let(:group_id) { nil }
      let(:workspace_info) { [] }

      before do
        login_as(user)
      end

      shared_examples 'successful ticket create for accessible client' do
        it 'creates a ticket successfully for accessible client' do
          post :create, construct_params(ticket: ticket_attributes)
          expect(response).to have_http_status(:created)
          expect(parsed_response['ticket']).to be_present
          expect(parsed_response['ticket']['id']).to be_present
          expect(parsed_response['ticket']['workspace_id']).to eq(ticket_attributes[:workspace_id])
        end
      end

      shared_examples 'renders access denied for inaccessible client' do
        it 'renders access denied for inaccessible client' do
          post :create, construct_params(ticket: ticket_attributes)
          expect(response).to have_http_status(:bad_request)
          expect(parsed_response['errors'][0]['code']).to eq('invalid_value')
          expect(parsed_response['errors'][0]['message']).to eq('You do not have access to the client')
        end
      end

      # Shared examples for ticket updates
      shared_examples 'successful update ticket' do
        before(:each) do
          stub_private_api
        end

        it 'validates tickets update successfully' do
          put(:update, construct_params(id: sample_ticket.display_id, ticket: { responder_id: user.id }))
          expect(response).to have_http_status(:ok)
          expect(parsed_response['ticket']['responder_id']).to eq(user.id)
        end
      end

      shared_examples 'access denied for update ticket' do
        it 'renders access denied for update ticket' do
          put(:update, construct_params(id: sample_ticket.display_id, ticket: { responder_id: user.id }))
          expect(response).to have_http_status(:forbidden)
          expect(parsed_response['code']).to eq('access_denied')
          expect(parsed_response['message']).to eq('You are not authorized to perform this action.')
        end
      end

      shared_examples 'successful quick_action update ticket' do
        before(:each) do
          stub_private_api
        end

        it 'updates ticket successfully' do
          params = construct_params({ id: sample_ticket.display_id, value: Ticket::TicketField::TicketStatus::CLOSED, assign: 'status', version: 'private' })
          put :quick_action, params
          expect(response).to have_http_status(:ok)
          expect(parsed_response['ticket']['status']).to eq(Ticket::TicketField::TicketStatus::CLOSED)
        end
      end

      shared_examples 'access denied for quick_action update ticket' do
        before(:each) do
          stub_private_api
        end

        it 'renders access denied for quick_action update ticket' do
          params = construct_params({ id: sample_ticket.display_id, value: Ticket::TicketField::TicketStatus::CLOSED, assign: 'status', version: 'private' })
          put(:quick_action, params)
          expect(response).to have_http_status(:forbidden)
          expect(parsed_response['code']).to eq('access_denied')
          expect(parsed_response['message']).to eq('You are not authorized to perform this action.')
        end
      end

      shared_examples 'successful assign_multiple ticket' do
        before(:each) do
          stub_private_api
        end

        it 'assigns tickets successfully' do
          params = { ids: [sample_ticket.display_id], group_id: group.id, responder_id: user.id }
          Sidekiq::Testing.inline! do
            put :assign_multiple, construct_params(params)
          end
          expect(response).to have_http_status(:no_content)
          expect(sample_ticket.reload.responder_id).to eq(user.id)
          expect(sample_ticket.reload.group_id).to eq(group.id)
        end
      end

      shared_examples 'access denied for assign_multiple ticket' do
        before(:each) do
          stub_private_api
        end

        it 'renders access denied for assign_multiple ticket' do
          params = { ids: [sample_ticket.display_id], responder_id: user.id }
          put(:assign_multiple, construct_params(params))
          expect(response).to have_http_status(:multi_status)
          expect(parsed_response['errors'][0]['code']).to eq('access_denied')
          expect(parsed_response['errors'][0]['ids']).to eq([sample_ticket.display_id])
          expect(parsed_response['errors'][0]['message']).to eq('You are not authorized to perform this action.')
        end
      end

      shared_examples 'successful view ticket' do
        it 'renders view ticket successfully' do
          get :show, controller_params({ id: sample_ticket.display_id })
          expect(response).to have_http_status(:ok)
          expect(parsed_response['ticket']['id']).to eq(sample_ticket.display_id)
        end
      end

      shared_examples 'access denied for view ticket' do
        it 'renders access denied for view ticket' do
          get :show, controller_params({ id: sample_ticket.display_id })
          expect(response).to have_http_status(:forbidden)
          expect(parsed_response['code']).to eq('access_denied')
          expect(parsed_response['message']).to eq('You are not authorized to perform this action.')
        end
      end

      shared_examples 'successful view ticket if the ticket is shared to the user' do
        context 'when ticket is shared with the user' do
          before(:each) do
            stub_private_api
            allow(controller).to receive(:ember_source?).and_return(true)
            sample_ticket.sharer_subscriptions.create(user_id: user.id)
          end

          it 'renders view ticket successfully' do
            get :show, controller_params({ id: sample_ticket.display_id })
            expect(response).to have_http_status(:ok)
            expect(parsed_response['ticket']['id']).to eq(sample_ticket.display_id)
          end
        end
      end

      shared_examples 'access denied for view ticket when shared with different user' do
        context 'when ticket is shared with a different user' do
          let(:other_user) { add_agent(@account, { role: role.id, user_roles_attributes: user_role_attributes, group_id: group.id, workspace_info: workspace_info }) }

          before(:each) do
            stub_private_api
            allow(controller).to receive(:ember_source?).and_return(true)
            sample_ticket.sharer_subscriptions.create(user_id: other_user.id)
          end

          it 'renders access denied when ticket is shared with different user' do
            get :show, controller_params({ id: sample_ticket.display_id })
            expect(response).to have_http_status(:forbidden)
            expect(parsed_response['code']).to eq('access_denied')
            expect(parsed_response['message']).to eq('You are not authorized to perform this action.')
          end
        end
      end

      # Shared examples for ticket show/update scope behaviors
      shared_examples 'ticket scope behaviors' do
        context 'when scope is entire_helpdesk' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

          include_examples 'successful update ticket'
          include_examples 'successful quick_action update ticket'
          include_examples 'successful assign_multiple ticket'
          include_examples 'successful view ticket'
        end

        context 'when scope is specified_groups' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
          let(:requester) { add_new_user(@account, { workspace_id: client.display_id }) }
          let(:sample_ticket) { create_ticket({ workspace_id: client.display_id, requester_id: requester.id }, group) }
          let(:group_id) { group.id }

          include_examples 'successful update ticket'
          include_examples 'successful quick_action update ticket'
          include_examples 'successful assign_multiple ticket'
          include_examples 'successful view ticket'

          context 'when group is not assigned to the tickets' do
            let(:requester) { add_new_user(@account, { workspace_id: client.display_id }) }
            let(:sample_ticket) { create_ticket({workspace_id: client.display_id, requester_id: requester.id}) }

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

            include_examples 'access denied for update ticket'
            include_examples 'access denied for quick_action update ticket'
            include_examples 'access denied for assign_multiple ticket'
            include_examples 'access denied for view ticket'
            include_examples 'successful view ticket if the ticket is shared to the user'
            include_examples 'access denied for view ticket when shared with different user'
          end
        end

        context 'when scope is assigned_items' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
          let!(:requester) { add_new_user(@account, { workspace_id: client.display_id }) }
          let(:sample_ticket) { create_ticket({workspace_id: client.display_id, responder_id: user.id, requester_id: requester.id}) }

          include_examples 'successful update ticket'
          include_examples 'successful quick_action update ticket'
          include_examples 'successful assign_multiple ticket'
          include_examples 'successful view ticket'

          context 'when responder is not assigned to the tickets' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
            let!(:requester) { add_new_user(@account, { workspace_id: client.display_id }) }
            let(:sample_ticket) { create_ticket({workspace_id: client.display_id, responder_id: nil, requester_id: requester.id}) }

            include_examples 'access denied for update ticket'
            include_examples 'access denied for quick_action update ticket'
            include_examples 'access denied for assign_multiple ticket'
            include_examples 'access denied for view ticket'
            include_examples 'successful view ticket if the ticket is shared to the user'
            include_examples 'access denied for view ticket when shared with different user'
          end
        end

        context 'when scope is member_groups' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
          let!(:requester) { add_new_user(@account, { workspace_id: client.display_id }) }
          let(:sample_ticket) { create_ticket({workspace_id: client.display_id, requester_id: requester.id}, group) }
          let(:group_id) { group.id }

          include_examples 'successful update ticket'
          include_examples 'successful quick_action update ticket'
          include_examples 'successful assign_multiple ticket'
          include_examples 'successful view ticket'

          context 'when group is not assigned to the tickets' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
            let!(:requester) { add_new_user(@account, { workspace_id: client.display_id }) }
            let(:sample_ticket) { create_ticket({workspace_id: client.display_id, requester_id: requester.id}) }

            include_examples 'access denied for update ticket'
            include_examples 'access denied for quick_action update ticket'
            include_examples 'access denied for assign_multiple ticket'
            include_examples 'access denied for view ticket'
            include_examples 'successful view ticket if the ticket is shared to the user'
            include_examples 'access denied for view ticket when shared with different user'
          end
        end
      end

      shared_examples 'ticket scope behaviors when user does not have access to client' do
        context 'when scope is entire_helpdesk' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

          include_examples 'access denied for update ticket'
          include_examples 'access denied for quick_action update ticket'
          include_examples 'access denied for assign_multiple ticket'
          include_examples 'access denied for view ticket'
          include_examples 'successful view ticket if the ticket is shared to the user'
          include_examples 'access denied for view ticket when shared with different user'
        end

        context 'when scope is specified_groups' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
          let!(:requester) { add_new_user(@account, { workspace_id: client.display_id }) }
          let(:sample_ticket) { create_ticket({workspace_id: client.display_id, requester_id: requester.id}, group) }
          let(:group_id) { group.id }

          include_examples 'access denied for update ticket'
          include_examples 'access denied for quick_action update ticket'
          include_examples 'access denied for assign_multiple ticket'
          include_examples 'access denied for view ticket'
          include_examples 'successful view ticket if the ticket is shared to the user'
          include_examples 'access denied for view ticket when shared with different user'
        end

        context 'when scope is assigned_items' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
          let!(:requester) { add_new_user(@account, { workspace_id: client.display_id }) }
          let(:sample_ticket) { create_ticket({workspace_id: client.display_id, responder_id: user.id, requester_id: requester.id}) }

          include_examples 'access denied for update ticket'
          include_examples 'access denied for quick_action update ticket'
          include_examples 'access denied for assign_multiple ticket'
          include_examples 'access denied for view ticket'
          include_examples 'successful view ticket if the ticket is shared to the user'
          include_examples 'access denied for view ticket when shared with different user'
        end

        context 'when scope is member_groups' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
          let!(:requester) { add_new_user(@account, { workspace_id: client.display_id }) }
          let(:sample_ticket) { create_ticket({workspace_id: client.display_id, requester_id: requester.id}, group) }
          let(:group_id) { group.id }

          include_examples 'access denied for update ticket'
          include_examples 'access denied for quick_action update ticket'
          include_examples 'access denied for assign_multiple ticket'
          include_examples 'access denied for view ticket'
          include_examples 'successful view ticket if the ticket is shared to the user'
          include_examples 'access denied for view ticket when shared with different user'
        end
      end

      describe 'Ticket Update' do
        context 'when user has access to all clients' do
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, assignment_scope: scope }
            ]
          end

          include_examples 'ticket scope behaviors'
        end

        context 'when user has access to both specific client and all clients' do
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: client.display_id, assignment_scope: scope },
              { role_id: role.id, workspace_id: global_workspace_id, assignment_scope: scope }
            ]
          end

          include_examples 'ticket scope behaviors'
        end

        context "when user has access only to the ticket's client" do
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: client.display_id, assignment_scope: scope }
            ]
          end

          include_examples 'ticket scope behaviors'
        end

        context 'when user has access to a different client' do
          let(:new_client) { create_client }
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: new_client.display_id, assignment_scope: scope }
            ]
          end

          include_examples 'ticket scope behaviors when user does not have access to client'
        end

        context 'when user has access to a client but no access to another' do
          let(:scope) { ::User::TOKEN_MAPPING_BY_KEY[:gl] } # entire_helpdesk scope
          let(:new_client_with_access) { create_client }

          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: new_client_with_access.display_id, assignment_scope: scope }
            ]
          end

          context 'creating ticket for new_client_with_access (should succeed)' do
            let(:ticket_attributes) { ticket_params_hash.merge(workspace_id: new_client_with_access.display_id) }

            include_examples 'successful ticket create for accessible client'
          end

          context 'creating ticket for new_client_without_access (should fail)' do
            let(:new_client_without_access) { create_client }
            let(:ticket_attributes) { ticket_params_hash.merge(workspace_id: new_client_without_access.display_id) }

            include_examples 'renders access denied for inaccessible client'
          end
        end
      end
    end
  end

  context 'when account is MSP - Ticket delete actions', account_mode: :msp do
    context 'when msp_client_acl is enabled' do
      before do
        @account.enable_msp_client_acl!
      end

      after do
        @account.clear_msp_client_acl!
      end

      let(:role) { create_role(privilege_list: %w[manage_tickets delete_ticket]) }
      let(:global_workspace_id) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
      let(:client) { create_client }
      let(:group) { create_group(@account, { workspace_id: global_workspace_id }) }
      let!(:user) { add_agent(@account, { role: role.id, user_roles_attributes: user_role_attributes, group_id: group_id, workspace_info: workspace_info }) }
      let(:deleted_ticket1) { create_ticket({workspace_id: client.display_id, deleted: true}) }
      let(:deleted_ticket2) { create_ticket({workspace_id: client.display_id, deleted: true}) }
      let(:deleted_ticket3) { create_ticket({workspace_id: client.display_id, deleted: true}) }
      let(:sample_ticket) { create_ticket({workspace_id: client.display_id}) }
      let(:group_id) { nil }
      let(:workspace_info) { [] }

      before do
        login_as(user)
      end

      # Shared examples for ticket delete
      shared_examples 'successful delete_forever ticket' do
        before(:each) do
          stub_private_api
        end

        it 'validates delete_forever successfully' do
          Sidekiq::Testing.inline! do
            delete :delete_forever, controller_params(ids: "#{deleted_ticket1.display_id}, #{deleted_ticket2.display_id}, #{deleted_ticket3.display_id}")
          end
          expect(response).to have_http_status(:no_content)
          expect(@account.tickets.find_by(id: deleted_ticket1.id)).to be_nil
          expect(@account.tickets.find_by(id: deleted_ticket2.id)).to be_nil
          expect(@account.tickets.find_by(id: deleted_ticket3.id)).to be_nil
        end
      end

      shared_examples 'access denied for delete_forever' do
        before(:each) do
          stub_private_api
        end

        it 'renders access denied for delete_forever' do
          Sidekiq::Testing.inline! do
            delete :delete_forever, controller_params(ids: "#{deleted_ticket1.display_id}, #{deleted_ticket2.display_id}, #{deleted_ticket3.display_id}")
          end
          expect(response).to have_http_status(:multi_status)
          expect(parsed_response['errors'][0]['code']).to eq('access_denied')
          expect(parsed_response['errors'][0]['message']).to eq('You are not authorized to perform this action.')
          expect(@account.tickets.find_by(id: deleted_ticket1.id)).to be_present
          expect(@account.tickets.find_by(id: deleted_ticket2.id)).to be_present
          expect(@account.tickets.find_by(id: deleted_ticket3.id)).to be_present
        end
      end

      shared_examples 'successful delete_multiple' do
        before(:each) do
          stub_private_api
        end

        it 'delete_multiple tickets successfully' do
          delete :delete_multiple, construct_params(ids: [deleted_ticket1.display_id, deleted_ticket2.display_id, deleted_ticket3.display_id])
          expect(response).to have_http_status(:no_content)
          expect(@account.tickets.find_by(id: deleted_ticket1.id)).to be_present
          expect(@account.tickets.find_by(id: deleted_ticket2.id)).to be_present
          expect(@account.tickets.find_by(id: deleted_ticket3.id)).to be_present
        end
      end

      shared_examples 'access denied for delete_multiple' do
        before(:each) do
          stub_private_api
        end

        it 'renders access denied for delete_multiple' do
          delete :delete_multiple, construct_params(ids: [deleted_ticket1.display_id, deleted_ticket2.display_id])
          expect(response).to have_http_status(:multi_status)
          expect(parsed_response['errors'][0]['ids']).to eq([deleted_ticket1.display_id, deleted_ticket2.display_id])
          expect(@account.tickets.find_by(id: deleted_ticket1.id)).to be_present
          expect(@account.tickets.find_by(id: deleted_ticket2.id)).to be_present
          expect(parsed_response['errors'][0]['code']).to eq('access_denied')
          expect(parsed_response['errors'][0]['message']).to eq('You are not authorized to perform this action.')
        end
      end

      shared_examples 'successful empty_trash ticket' do
        before(:each) do
          stub_private_api
          deleted_ticket1
          deleted_ticket2
          deleted_ticket3
        end

        it 'empty_trash tickets successfully' do
          Sidekiq::Testing.inline! do
            delete :empty_trash, format: :json
          end
          expect(response).to have_http_status(:no_content)
          expect(Helpdesk::Ticket.find_by(display_id: deleted_ticket1.display_id)).to be_nil
          expect(Helpdesk::Ticket.find_by(display_id: deleted_ticket2.display_id)).to be_nil
          expect(Helpdesk::Ticket.find_by(display_id: deleted_ticket3.display_id)).to be_nil
        end
      end

      shared_examples 'access denied for empty_trash ticket' do
        before(:each) do
          stub_private_api
          deleted_ticket1
          deleted_ticket2
          deleted_ticket3
        end

        it 'renders does not empty_trash the tickets if there is no access' do
          delete :empty_trash, format: :json
          expect(response).to have_http_status(:no_content)
          expect(Helpdesk::Ticket.find_by(display_id: deleted_ticket1.display_id)).to be_present
          expect(Helpdesk::Ticket.find_by(display_id: deleted_ticket2.display_id)).to be_present
          expect(Helpdesk::Ticket.find_by(display_id: deleted_ticket3.display_id)).to be_present
        end
      end

      # Shared examples for ticket delete scope behaviors
      shared_examples 'ticket delete scope behaviors' do
        context 'when scope is entire_helpdesk' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

          include_examples 'successful delete_forever ticket'
          include_examples 'successful delete_multiple'
          include_examples 'successful empty_trash ticket'
        end

        context 'when scope is specified_groups' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
          let(:deleted_ticket1) { create_ticket({workspace_id: client.display_id, deleted: true}, group) }
          let(:deleted_ticket2) { create_ticket({workspace_id: client.display_id, deleted: true}, group) }
          let(:deleted_ticket3) { create_ticket({workspace_id: client.display_id, deleted: true}, group) }
          let(:group_id) { group.id }

          include_examples 'successful delete_forever ticket'
          include_examples 'successful delete_multiple'
          include_examples 'successful empty_trash ticket'

          context 'when group is not assigned to the tickets' do
            let(:deleted_ticket1) { create_ticket({workspace_id: client.display_id, deleted: true}) }
            let(:deleted_ticket2) { create_ticket({workspace_id: client.display_id, deleted: true}) }
            let(:deleted_ticket3) { create_ticket({workspace_id: client.display_id, deleted: true}) }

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

            include_examples 'access denied for delete_forever'
            include_examples 'access denied for delete_multiple'
            include_examples 'access denied for empty_trash ticket'
          end
        end

        context 'when scope is assigned_items' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
          let(:deleted_ticket1) { create_ticket({workspace_id: client.display_id, responder_id: user.id, deleted: true}) }
          let(:deleted_ticket2) { create_ticket({workspace_id: client.display_id, responder_id: user.id, deleted: true}) }
          let(:deleted_ticket3) { create_ticket({workspace_id: client.display_id, responder_id: user.id, deleted: true}) }

          include_examples 'successful delete_forever ticket'
          include_examples 'successful delete_multiple'
          include_examples 'successful empty_trash ticket'

          context 'when responder is not assigned to the tickets' do
            let(:deleted_ticket1) { create_ticket({workspace_id: client.display_id, responder_id: nil, deleted: true}) }
            let(:deleted_ticket2) { create_ticket({workspace_id: client.display_id, responder_id: nil, deleted: true}) }
            let(:deleted_ticket3) { create_ticket({workspace_id: client.display_id, responder_id: nil, deleted: true}) }

            include_examples 'access denied for delete_forever'
            include_examples 'access denied for delete_multiple'
            include_examples 'access denied for empty_trash ticket'
          end
        end

        context 'when scope is member_groups' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
          let(:deleted_ticket1) { create_ticket({workspace_id: client.display_id, deleted: true}, group) }
          let(:deleted_ticket2) { create_ticket({workspace_id: client.display_id, deleted: true}, group) }
          let(:deleted_ticket3) { create_ticket({workspace_id: client.display_id, deleted: true}, group) }
          let(:group_id) { group.id }

          include_examples 'successful delete_forever ticket'
          include_examples 'successful delete_multiple'
          include_examples 'successful empty_trash ticket'

          context 'when group is not assigned to the tickets' do
            let(:deleted_ticket1) { create_ticket({workspace_id: client.display_id, deleted: true}) }
            let(:deleted_ticket2) { create_ticket({workspace_id: client.display_id, deleted: true}) }
            let(:deleted_ticket3) { create_ticket({workspace_id: client.display_id, deleted: true}) }

            include_examples 'access denied for delete_forever'
            include_examples 'access denied for delete_multiple'
            include_examples 'access denied for empty_trash ticket'
          end
        end
      end

      shared_examples 'delete ticket scope behaviors with access denied' do
        context 'when scope is entire_helpdesk' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

          include_examples 'access denied for delete_forever'
          include_examples 'access denied for delete_multiple'
          include_examples 'access denied for empty_trash ticket'
        end

        context 'when scope is specified_groups' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
          let(:deleted_ticket1) { create_ticket({workspace_id: client.display_id, deleted: true}, group) }
          let(:deleted_ticket2) { create_ticket({workspace_id: client.display_id, deleted: true}, group) }
          let(:deleted_ticket3) { create_ticket({workspace_id: client.display_id, deleted: true}, group) }
          let(:group_id) { group.id }

          include_examples 'access denied for delete_forever'
          include_examples 'access denied for delete_multiple'
          include_examples 'access denied for empty_trash ticket'
        end

        context 'when scope is assigned_items' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
          let(:deleted_ticket1) { create_ticket({workspace_id: client.display_id, responder_id: user.id, deleted: true}) }
          let(:deleted_ticket2) { create_ticket({workspace_id: client.display_id, responder_id: user.id, deleted: true}) }
          let(:deleted_ticket3) { create_ticket({workspace_id: client.display_id, responder_id: user.id, deleted: true}) }

          include_examples 'access denied for delete_forever'
          include_examples 'access denied for delete_multiple'
          include_examples 'access denied for empty_trash ticket'
        end

        context 'when scope is member_groups' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
          let(:deleted_ticket1) { create_ticket({workspace_id: client.display_id, deleted: true}, group) }
          let(:deleted_ticket2) { create_ticket({workspace_id: client.display_id, deleted: true}, group) }
          let(:deleted_ticket3) { create_ticket({workspace_id: client.display_id, deleted: true}, group) }
          let(:group_id) { group.id }

          include_examples 'access denied for delete_forever'
          include_examples 'access denied for delete_multiple'
          include_examples 'access denied for empty_trash ticket'
        end
      end

      describe 'Ticket Delete' do
        context 'when user has access to all clients' do
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, assignment_scope: scope }
            ]
          end

          include_examples 'ticket delete scope behaviors'
        end

        context 'when user has access to both specific client and all clients' do
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: client.display_id, assignment_scope: scope },
              { role_id: role.id, workspace_id: global_workspace_id, assignment_scope: scope }
            ]
          end

          include_examples 'ticket delete scope behaviors'
        end

        context "when user has access only to the ticket's client" do
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: client.display_id, assignment_scope: scope }
            ]
          end

          include_examples 'ticket delete scope behaviors'
        end

        context 'when user has access to a different client' do
          let(:new_client) { create_client }
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: new_client.display_id, assignment_scope: scope }
            ]
          end

          include_examples 'delete ticket scope behaviors with access denied'
        end
      end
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

      describe 'Bulk actions' do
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

        before do
          login_as(user)
        end

        # Shared examples for bulk ticket actions with permission scoping
        shared_examples 'bulk action with permission scoping' do |action_method, http_method, success_status, success_assertions|
          context 'when user has access to all clients' do
            let(:user_role_attributes) do
              [
                { role_id: role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, assignment_scope: scope }
              ]
            end

            context 'when scope is entire_helpdesk' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

              it "successfully performs #{action_method}" do
                Sidekiq::Testing.inline! do
                  send(http_method, action_method, construct_params({ids: ticket_display_ids}))
                end
                expect(response).to have_http_status(success_status)
                instance_eval(&success_assertions) if success_assertions
              end
            end

            context 'when scope is specified_groups' do
              let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
              let(:ticket1) { create_ticket({workspace_id: client1.display_id}, group) }
              let(:ticket2) { create_ticket({workspace_id: client2.display_id}, group) }
              let(:group_id) { group.id }

              it "successfully performs #{action_method}" do
                Sidekiq::Testing.inline! do
                  send(http_method, action_method, construct_params({ids: ticket_display_ids}))
                end
                expect(response).to have_http_status(success_status)
                instance_eval(&success_assertions) if success_assertions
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

                it 'renders access denied response' do
                  send(http_method, action_method, construct_params({ids: ticket_display_ids}))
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

              it "successfully performs #{action_method}" do
                Sidekiq::Testing.inline! do
                  send(http_method, action_method, construct_params({ids: ticket_display_ids}))
                end
                expect(response).to have_http_status(success_status)
                instance_eval(&success_assertions) if success_assertions
              end

              context 'when group is not assigned to the ticket' do
                let(:ticket1) { create_ticket({workspace_id: client1.display_id}) }
                let(:ticket2) { create_ticket({workspace_id: client2.display_id}) }

                it 'renders access denied response' do
                  send(http_method, action_method, construct_params({ids: ticket_display_ids}))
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

              it "successfully performs #{action_method}" do
                Sidekiq::Testing.inline! do
                  send(http_method, action_method, construct_params({ids: ticket_display_ids}))
                end
                expect(response).to have_http_status(success_status)
                instance_eval(&success_assertions) if success_assertions
              end

              context 'when ticket is not assigned to the user' do
                let(:ticket1) { create_ticket({workspace_id: client1.display_id, responder_id: nil}) }
                let(:ticket2) { create_ticket({workspace_id: client2.display_id, responder_id: nil}) }

                it 'renders access denied response' do
                  send(http_method, action_method, construct_params({ids: ticket_display_ids}))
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

              it 'renders partial success response for accessible tickets only' do
                send(http_method, action_method, construct_params({ids: ticket_display_ids}))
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

              it 'renders partial success response for accessible tickets only' do
                send(http_method, action_method, construct_params({ids: ticket_display_ids}))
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

                it 'renders access denied response for all tickets' do
                  send(http_method, action_method, construct_params({ids: ticket_display_ids}))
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

              it 'renders partial success response for accessible tickets only' do
                send(http_method, action_method, construct_params({ids: ticket_display_ids}))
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

                it 'renders access denied response for all tickets' do
                  send(http_method, action_method, construct_params({ids: ticket_display_ids}))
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

              it 'renders partial success response for accessible tickets only' do
                send(http_method, action_method, construct_params({ids: ticket_display_ids}))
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

                it 'renders access denied response for all tickets' do
                  send(http_method, action_method, construct_params({ids: ticket_display_ids}))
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

        describe 'PUT #pick_up' do
          include_examples 'bulk action with permission scoping', :pick_up, :put, :no_content, proc {
            expect(ticket1.reload.responder_id).to eq(user.id)
            expect(ticket2.reload.responder_id).to eq(user.id)
          }
        end

        describe 'POST #close_multiple' do
          include_examples 'bulk action with permission scoping', :close_multiple, :post, :no_content, proc {
            expect(ticket1.reload.status).to eq(::Ticket::TicketField::TicketStatus::CLOSED)
            expect(ticket2.reload.status).to eq(::Ticket::TicketField::TicketStatus::CLOSED)
          }
        end

        describe 'POST #spam_multiple' do
          include_examples 'bulk action with permission scoping', :spam_multiple, :post, :ok, proc {
            expect(ticket1.reload.spam).to be_truthy
            expect(ticket2.reload.spam).to be_truthy
          }
        end
      end
    end
  end

  describe '#tracking first time visit to ticket by assigned agent', account_mode: :msp do
    context 'when advanced_time_tracking enabled (MSP)' do

      before(:each) do
        stub_private_api
        @test_ticket = create_ticket({responder_id: @agent.id})
      end

      before_all do
        @test_agent = add_agent_to_account(@account, { active: true })
      end

      context 'with auto_start_timer setting is set to true' do

        before do
          allow(Config).to receive(:time_tracking_config).and_return({
            time_sheet_configs: { start_day_of_week: 1 },
            ticket_time_entry_configs: { auto_start_timer: true,  disable_time_tracking_by_status_ids: [4, 5]}
          })
        end

        context '#show action' do
          it 'should send auto_start_timer as true if the assigned agent is visiting the ticket for first time' do
            get :show, controller_params({id: @test_ticket.display_id})
            assert_response(200)
            expect(parsed_response['ticket']['auto_start_timer']).to be_truthy
          end

          it 'should send auto_start_timer as false if the ticket status is among disabled actions status' do
            @test_ticket = create_ticket({responder_id: @agent.id, status: 4})
            get :show, controller_params({id: @test_ticket.display_id})
            assert_response(200)
            expect(parsed_response['ticket']['auto_start_timer']).to be_falsey
          end

          it 'should send auto_start_timer as false if the another agent is visiting the ticket for first time' do
            @test_ticket = create_ticket()
            get :show, controller_params({id: @test_ticket.display_id})
            assert_response(200)
            expect(parsed_response['ticket']['auto_start_timer']).to be_falsey
          end

          it 'should send auto_start_timer as false if the assigned agent is visiting the ticket for second time' do
            get :show, controller_params({id: @test_ticket.display_id})
            assert_response(200)
            get :show, controller_params({id: @test_ticket.display_id})
            assert_response(200)
            expect(parsed_response['ticket']['auto_start_timer']).to be_falsey
          end
        end
      end

      context 'with auto_start_timer setting is set to false' do

        before do
          allow(Config).to receive(:time_tracking_config).and_return({
            time_sheet_configs: { start_day_of_week: 1 },
            ticket_time_entry_configs: { auto_start_timer: false,  disable_time_tracking_by_status_ids: [4, 5]}
          })
        end

        context '#show action' do
          it 'should send auto_start_timer as false if the assigned agent is visiting the ticket for first time' do
            get :show, controller_params({id: @test_ticket.display_id})
            assert_response(200)
            expect(parsed_response['ticket']['auto_start_timer']).to be_falsey
          end

          it 'should not even set the redis key' do
            get :show, controller_params({id: @test_ticket.display_id})
            assert_response(200)
            expect(::BaseRedis.get_key(first_time_visit_redis_key(@account.id, @test_ticket))).to be_nil
          end
        end
      end
    end
  end

  def ticket_itil_association_model_changes(type, item)
    mapping_secondary_type = item.class.name.eql?('Itil::Problem') ? 'problem' : 'change'
    item_details = { type: item.class.name, mapping_type: "ticket_#{mapping_secondary_type}" }
    {
     "#{type}_association" => [
      item_details.merge(id: item.display_id, name: item.subject)
    ],
    "#{type}": item_details.merge(display_id: item.display_id , id: item.id, name: item.subject)
    }
  end

  def change_itil_association_model_changes(type , ticket)
    item_details = {type: 'associated_ticket'  , mapping_type: 'ticket_change'}
    {
      "#{type}": item_details.merge( subject: ticket.subject , display_id: ticket.display_id, id: ticket.id )
    }
  end

  def problem_itil_association_model_changes(type , ticket)
    item_details = {type: 'associated_ticket'  , mapping_type: 'ticket_problem'}
    {
      "#{type}": item_details.merge( subject: ticket.subject , display_id: ticket.display_id, id: ticket.id )
    }
  end

  private

  def create_business_rule(option_params = {})
    Account.current.features.business_rules.create unless Account.current.business_rules_enabled?
    @business_rule = Account.current.business_rules.new(
      name: Faker::Lorem.words(number: 10).join(' '),
      description: Faker::Lorem.paragraph,
      module_type: BusinessRules::Constants::MODULE_TYPE[:ticket],
      user_type: BusinessRules::Constants::USER_TYPE[:agent],
      form_type: option_params[:form_type] || 3,
      rule_data: option_params[:rule_data] || {action_data: {action: [{name: %w(responder_id group_id), property: 'mandate'}]}, condition_data: {all: nil}},
      state: 3,
      flags: option_params[:flag] || 1,
      rule_type: option_params[:rule_type] || 3,
      workspace_id: option_params[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    )
    @business_rule.position = 1
    @business_rule.save
    @business_rule
  end

  def mock_admin_user
    allow_any_instance_of(User).to receive(:is_account_admin?).and_return(true)
    allow_any_instance_of(User).to receive(:is_admin?).and_return(true)
  end

  def tickets(count)
    tickets = []
    count.times do
      tickets << create_ticket(ticket_params_hash)
    end
    tickets
  end

  def ws_ticket_params_hash(options: {})
    subject = Faker::Lorem.words(number: 10).join(' ')
    description = Faker::Lorem.paragraph
    email = Faker::Internet.email
    params_hash = { email: email, description: description, subject: subject,
                    priority: 2, status: 2, type: options[:type] || 'Incident', responder_id: @agent.id, source: 1,
                    due_by: 14.days.since.iso8601, workspace_id: options[:workspace_id], fr_due_by: 1.day.since.iso8601, custom_fields: {} }
    params_hash
  end

  def ticket_params_hash(options: {})
    # cc_emails = [Faker::Internet.email, Faker::Internet.email]
    subject = Faker::Lorem.words(number: 10).join(' ')
    description = Faker::Lorem.paragraph
    email = Faker::Internet.email
    tags = [Faker::Name.name, Faker::Name.name]
    @create_group ||= create_group_with_agents(@account, agent_list: [@agent.id])
    params_hash = { email: email, description: description, subject: subject,
                      priority: 2, status: 2, type: options[:type] || 'Incident', responder_id: @agent.id, source: 1, tags: tags,
                      due_by: 14.days.since.iso8601, fr_due_by: 1.day.since.iso8601, group_id: @create_group.id, custom_fields: {} }
    params_hash
  end

  def update_ticket_params_hash(ticket_type = 'Incident')
    agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id)
    subject = Faker::Lorem.words(number: 10).join(' ')
    description = Faker::Lorem.paragraph
    @update_group ||= create_group_with_agents(@account, agent_list: [agent.id])
    params_hash = { description: description, subject: subject, priority: 4, status: 2, type: ticket_type,
                    responder_id: agent.id, source: 3, tags: %w[update_tag1 update_tag2],
                    due_by: 12.days.since.iso8601, fr_due_by: 4.days.since.iso8601, group_id: @update_group.id }
    params_hash
  end

  def fetch_ticket
    ticket = Account.current.tickets.where('source != ?', 10).last || create_ticket(ticket_params_hash)
    ticket
  end

  def enable_esm
    @account.technicians.first.make_current
  end

  def give_access_for_workspaces
    allow_any_instance_of(Ticket::TicketsController).to receive(:allowed_to_access?).and_return(true)
    allow_any_instance_of(Ticket::TicketsController).to receive(:check_user_workspace).and_return(true)
    allow_any_instance_of(Ticket::TicketsController).to receive(:accessible_workspace).and_return(true)
  end

  def destroy_business_rule
    @business_rule.destroy if @business_rule
    Account.current.features.business_rules.destroy if Account.current.business_rules_enabled?
  end

  def create_closure_rules(workspace_id = Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
    @closure_rules = FactoryBot.build(:config,
      account_id: @account.id,
      config: {ticket: {incident: {closed: ['check_ticket_time_tracker'], resolved: []}, service_request: {closed: [], resolved: []}}},
      config_type: ::Config::TYPES[:closure_rules_ticket],
      created_at: Time.zone.now.to_f,
      updated_at: Time.zone.now.to_f,
      workspace_id: workspace_id)
    @closure_rules.save
  end

  def destroy_closure_rules
    @closure_rules.destroy if @closure_rules
  end

  def ticket_mapping_setup
    Account.current.flexifield_def_entries.destroy_all
    ticket_one = create_ticket({workspace_id: primary_workspace.display_id})
    ticket_two = create_ticket({workspace_id: primary_workspace.display_id})
    ticket_three = create_ticket({workspace_id: primary_workspace.display_id})
    TicketMappings.create(predecessor_ticket_id: ticket_one.id, successor_ticket_id: ticket_two.id, account_id: @account.id)
    TicketMappings.create(predecessor_ticket_id: ticket_two.id, successor_ticket_id: ticket_three.id, account_id: @account.id)
    return [ticket_one, ticket_two, ticket_three]
  end

  def enable_move_ws_checks

    give_access_for_workspaces
    @agent.user_roles.each do |user_role|
      RoleAssignmentService::Update.new(user_role_obj: user_role, user_role_params: {workspace_id: Workspace.primary_workspace_display_id}).call
    end
    @agent.workspace_privileges.create({ workspace_id: Workspace.primary_workspace_display_id })
  end

  def disable_move_ws_checks

    @agent.workspace_privileges.find_by(workspace_id: Workspace.primary_workspace_display_id).try(:destroy)
  end

  def link_problem(ticket, problem)
    map_itil_records(ticket, problem.id, :problem, :link)
  end

  def get_authorization(scope_value, privilege_list = nil)
    privilege_list = privilege_list || %w(manage_tickets 0 delete_ticket)
    role = create_role( { name: Faker::Name.name, privilege_list: privilege_list})
    role_arr = [{ role_id: role.id, scope: scope_value }]
    restricted_agent = add_agent(@account, name: Faker::Name.name, active: 1, user_roles_attributes: role_arr)
    ActionController::HttpAuthentication::Basic.encode_credentials(restricted_agent.single_access_token, 'X')
  end

  def assoicate_parent_child_tickets(parent_ticket, child_ticket)
    association = parent_ticket.minor_tickets_association.build(minor_ticket_id: child_ticket.id)
    association.save
  end

  def workspace_setup

    allow(Workspace).to receive(:current_workspace).and_return(@account.workspaces.primary_workspace)
    add_agent_to_workspace(@agent, {privilege_list: %w[manage_tickets]})
    Account.current.flexifield_def_entries.destroy_all
  end

  def export_params_constructor
    export_params = { data_hash: [{condition: 'created_at', operator: 'is_greater_than', type: 'default', value: 'six_months'}],
    ticket_state_filter: 'created_at', date_filter: '30', start_date: '', end_date: '', export_fields: { display_id: 'Ticket Id',
    subject: 'Subject', description: 'Description', status_name: 'Status', priority_name: 'Priority', source_name: 'Source',
    ticket_type: 'Type', department_name: 'Department', requester_name: 'Requester Name', requester_info: 'Requester Email', responder_name: 'Agent',
    group_name: 'Group', created_at: 'Created Time', due_by: 'Due by Time', resolved_at: 'Resolved Time', closed_at: 'Closed Time', updated_at: 'Last Updated Time', first_response_time: 'Initial Response Time',
    time_tracked_hours: 'Time Tracked', first_res_time_bhrs: 'First Response Time (in Hrs)', resolution_time_bhrs: 'Resolution Time (in Hrs)', outbound_count: 'Agent interactions', inbound_count: 'Customer interactions',
    resolution_status: 'Resolution Status', first_response_status: 'First Response Status', ticket_tags: 'Tags', ticket_survey_results: 'Survey Result', category: 'Category', sub_category: 'Sub-Category', item_category: 'Item' }, custom_fields: {} }
    export_params
  end

  def scenario_tag_update_model_changes(key, tags, scn_automator, ticket)
    {}.tap do |tag_hash|
      tag_hash[:scenario_executed] = { id: scn_automator.id, name: scn_automator.name }
      tag_hash["tags_#{key}".to_sym] = tags
      tag_hash[:tags] = { key.to_sym => tags }
      tag_hash[:ticket_tags] = [Enrichment::Constant::DONT_CARE_VALUE, ticket.tags.map(&:name)]
    end
  end

  def tag_update_model_changes(key, tags, ticket)
    {}.tap do |tag_hash|
      tag_hash["tags_#{key}".to_sym] = tags
      tag_hash[:tags] = { key.to_sym => tags }
      tag_hash[:ticket_tags] = [Enrichment::Constant::DONT_CARE_VALUE, ticket.tags.map(&:name)]
    end
  end

  def first_time_visit_redis_key(account_id, ticket_obj)
    ::Redis::RedisKeys::FIRST_TIME_VISIT_BY_ASSIGNED_AGENT % {
      account_id:  account_id,
      display_id: ticket_obj.display_id,
      module_name: ticket_obj.class.to_s.demodulize.downcase
    }
  end

  class Response
    attr_accessor :body, :status, :response_headers

    def initialize(body)
      @body = body
      @status = 200
      @response_headers = {}
    end
  end
end
