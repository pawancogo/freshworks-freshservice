# frozen_string_literal: true

require 'spec_helper'
require Rails.root.join('components/change/spec/helpers/change/change_task_test_helper.rb')
require Rails.root.join('components/task/spec/helpers/task/business_rule_test_helper.rb')

RSpec.describe Task::TaskListsController, type: :controller, v2_controller: true do
  routes { Task::Engine.routes }
  include ControllerTestHelper
  include TaskHelper
  include Ticket::TicketTaskTestHelper
  include Ticket::TicketsTestHelper
  include GroupHelper
  include Itil::ChangeHelper
  include Change::ChangeTaskTestHelper
  include ClientHelper
  include WorkspaceHelper
  include WorkspacesHelper
  include BusinessRuleHelper
  include Task::BusinessRuleTestHelper
  include Itil::ProblemHelper
  include ProblemTaskTestHelper

  before { setup }

  def wrap_cname(params)
    { task_list: params }
  end

  RSpec.shared_examples 'task update when agent is part/not part of the workspace' do
    let(:ticket) { create_ticket(workspace_id: workspace.display_id) }
    let(:task) { create_ticket_task(ticket_id: ticket.id, workspace_id: workspace.display_id, skip_validation: true) }
    let(:agent_data_role1) { create_role({ name: Faker::Name.name, role_type: Role::ROLE_TYPES[:data]}) }
    let(:user_role_attributes1) do
      [
        { role_id: agent_data_role1.id, workspace_id: workspace.display_id }
      ]
    end
    let(:user_role_attributes2) do
      [
        { role_id: agent_data_role1.id, workspace_id: workspace2.display_id }
      ]
    end
    let(:agent1) { add_test_agent(@account, { role: agent_data_role1.id, user_roles_attributes: user_role_attributes1 }) }
    let(:agent2) { add_test_agent(@account, { role: agent_data_role1.id, user_roles_attributes: user_role_attributes2 }) }

    it 'returns an error owner does not have access to the workspace' do
      patch :quick_action, construct_params({ assign: 'agent_group', sub_value: agent2.id, id: task.display_id })
      expect(response).to have_http_status(:bad_request)
      expect(task.reload.owner_id).to eq(nil)
      expect(parsed_response['errors'][0]['message']).to eq(I18n.t('itil.change.tasks.invalid_agent'))
    end

    it 'updates the task owner has access to the workspace' do
      patch :quick_action, construct_params({ assign: 'agent_group', sub_value: agent1.id, id: task.display_id })
      expect(response).to have_http_status(:ok)
      expect(task.reload.owner_id).to eq(agent1.id)
    end
  end

  describe '#quick_action' do
    before(:each) do
      @agent.make_current
      @ticket = create_ticket
      @task = create_ticket_task(ticket_id: @ticket.id)
      stub_private_api
    end

    context 'when account mode is ITSM' do
      before(:each) do
        stub_private_api
        allow_any_instance_of(Account).to receive(:ola_policy_enabled?).and_return(false)
        allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)
      end

      let(:workspace) { Workspace.primary_workspace }
      let(:workspace2) { create_workspace({ primary: false }) }

      it_behaves_like 'task update when agent is part/not part of the workspace', :workspace, :workspace2
    end

    context 'account mode is MSP', account_mode: :msp do
      before(:each) do
        stub_private_api
        allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)
      end

      let(:workspace) { create_client(state: Workspace::WORKSPACE_STATE[:active]) }
      let(:workspace2) { create_client(state: Workspace::WORKSPACE_STATE[:active]) }

      it_behaves_like 'task update when agent is part/not part of the workspace', :workspace, :workspace2
    end

    it 'should inline udpate agent/group for a task' do
      updated_group = create_group_with_agents(@account, { agent_list: [@agent.id] } )
      patch :quick_action, construct_params({ assign: 'agent_group', value: updated_group.id, sub_value: @agent.id, id: @task.display_id })
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      @task.reload
      expect(@task.group_id).to be_eql(updated_group.id)
      expect(@task.owner_id).to be_eql(@agent.id)
    end

    it 'should inline udpate status for a task' do
      patch :quick_action, construct_params({ assign: 'status', value: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress], id: @task.display_id })
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      @task.reload
      expect(@task.status).to be_eql(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
    end

    it 'should not inline update soft deleted status for a task' do
      create_task_custom_statuses(:ticket)
      patch :quick_action, construct_params({ assign: 'status', value: 14, id: @task.display_id })
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      response_data = JSON.parse(response.body)
      expect(response_data['description']).to eql('Validation failed')
      expect(response_data['errors'][0]['message']).to eql(ErrorConstants::ERROR_MESSAGES[:invalid_status_id])
    end

    it 'should not inline update agent/group when task is mapped to soft deleted status' do
      task = create_ticket_task(ticket_id: @ticket.id)
      task.status = 14
      task.save!(validate: false)
      updated_group = create_group_with_agents(@account, { agent_list: [@agent.id] } )
      patch :quick_action, construct_params({ assign: 'agent_group', value: updated_group.id, sub_value: @agent.id, id: task.display_id })
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      response_data = JSON.parse(response.body)
      expect(response_data['description']).to eql('Validation failed')
      expect(response_data['errors'][0]['message']).to eql(ErrorConstants::ERROR_MESSAGES[:invalid_status_id])
    end

    context 'closed parent - task quick action' do

      before(:each) do
        @agent.make_current
        @test_ticket = create_ticket
        @ticket_task = create_ticket_task(ticket_id: @test_ticket.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed])
        @test_change = create_change
        @change_task = create_change_task(change_id: @test_change.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed])

        # close parents
        @test_ticket.status = ::Ticket::TicketField::TicketStatus::CLOSED
        @test_ticket.save!

        @test_change.status = Itil::ChangeConstants::CLOSED
        @test_change.save!(validate: false)
      end

      context 'task sequencing featured enabled' do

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

        let(:role) { create_role(privilege_list: %w[manage_tickets manage_ticket_tasks]) }
        let(:global_workspace_id) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
        let(:client) { create_client }
        let(:group) { create_group(@account, { workspace_id: global_workspace_id }) }
        let!(:user) { add_agent(@account, { role: role.id, user_roles_attributes: user_role_attributes, group_id: group_id, workspace_info: workspace_info }) }
        let(:ticket) { create_ticket({workspace_id: client.display_id}) }
        let(:task) { create_ticket_task(ticket_id: ticket.id) }
        let(:group_id) { nil }
        let(:workspace_info) { [] }
        let(:params) do
          {
            assign: 'status',
            value: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress],
            id: task.display_id
          }
        end
        before do
          login_as(user)
        end

        context 'when user has access to all clients' do
          let(:user_role_attributes) do
            [
              { role_id: role.id, workspace_id: global_workspace_id, assignment_scope: scope }
            ]
          end

          context 'when scope is entire_helpdesk' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

            it 'updates the task status' do
              patch :quick_action, construct_params(params)
              expect(response).to have_http_status(:ok)
              expect(task.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
            end
          end

          context 'when scope is specified_groups' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
            let(:task) { create_ticket_task(ticket_id: ticket.id, group_id: group.id) }
            let(:group_id) { group.id }

            it 'updates the task status' do
              patch :quick_action, construct_params(params)
              expect(response).to have_http_status(:ok)
              expect(task.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
            end

            context 'when group is not assigned to the ticket' do
              let(:task) { create_ticket_task(ticket_id: ticket.id) }

              it 'renders not found' do
                patch :quick_action, construct_params(params)
                expect(response).to have_http_status(:not_found)
              end
            end
          end

          context 'when scope is assigned_items' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
            let(:task) { create_ticket_task(ticket_id: ticket.id, owner_id: user.id) }

            it 'updates the task status' do
              patch :quick_action, construct_params(params)
              expect(response).to have_http_status(:ok)
              expect(task.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
            end

            context 'when responder is not assigned to the ticket' do
              let(:task) { create_ticket_task(ticket_id: ticket.id) }

              it 'renders not found' do
                patch :quick_action, construct_params(params)
                expect(response).to have_http_status(:not_found)
              end
            end
          end

          context 'when scope is member_groups' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
            let(:task) { create_ticket_task(ticket_id: ticket.id, group_id: group.id) }
            let(:group_id) { group.id }

            it 'updates the task status' do
              patch :quick_action, construct_params(params)
              expect(response).to have_http_status(:ok)
              expect(task.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
            end

            context 'when group is not assigned to the ticket' do
              let(:task) { create_ticket_task(ticket_id: ticket.id) }

              it 'renders not found' do
                patch :quick_action, construct_params(params)
                expect(response).to have_http_status(:not_found)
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

            it 'updates the task status' do
              patch :quick_action, construct_params(params)
              expect(response).to have_http_status(:ok)
              expect(task.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
            end
          end

          context 'when scope is specified_groups' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
            let(:task) { create_ticket_task(ticket_id: ticket.id, group_id: group.id) }
            let(:group_id) { group.id }

            it 'updates the task status' do
              patch :quick_action, construct_params(params)
              expect(response).to have_http_status(:ok)
              expect(task.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
            end

            context 'when group is not assigned to the ticket' do
              let(:task) { create_ticket_task(ticket_id: ticket.id) }

              it 'renders not found' do
                patch :quick_action, construct_params(params)
                expect(response).to have_http_status(:not_found)
              end
            end
          end

          context 'when scope is assigned_items' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
            let(:task) { create_ticket_task(ticket_id: ticket.id, owner_id: user.id) }

            it 'updates the task status' do
              patch :quick_action, construct_params(params)
              expect(response).to have_http_status(:ok)
              expect(task.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
            end

            context 'when responder is not assigned to the ticket' do
              let(:task) { create_ticket_task(ticket_id: ticket.id) }

              it 'renders not found' do
                patch :quick_action, construct_params(params)
                expect(response).to have_http_status(:not_found)
              end
            end
          end

          context 'when scope is member_groups' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
            let(:task) { create_ticket_task(ticket_id: ticket.id, group_id: group.id) }
            let(:group_id) { group.id }

            it 'updates the task status' do
              patch :quick_action, construct_params(params)
              expect(response).to have_http_status(:ok)
              expect(task.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
            end

            context 'when group is not assigned to the ticket' do
              let(:task) { create_ticket_task(ticket_id: ticket.id) }

              it 'renders not found' do
                patch :quick_action, construct_params(params)
                expect(response).to have_http_status(:not_found)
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

            it 'updates the task status' do
              patch :quick_action, construct_params(params)
              expect(response).to have_http_status(:ok)
              expect(task.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
            end
          end

          context 'when scope is specified_groups' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
            let(:task) { create_ticket_task(ticket_id: ticket.id, group_id: group.id) }
            let(:group_id) { group.id }

            it 'updates the task status' do
              patch :quick_action, construct_params(params)
              expect(response).to have_http_status(:ok)
              expect(task.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
            end

            context 'when group is not assigned to the ticket' do
              let(:task) { create_ticket_task(ticket_id: ticket.id) }

              it 'renders not found' do
                patch :quick_action, construct_params(params)
                expect(response).to have_http_status(:not_found)
              end
            end
          end

          context 'when scope is assigned_items' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
            let(:task) { create_ticket_task(ticket_id: ticket.id, owner_id: user.id) }

            it 'updates the task status' do
              patch :quick_action, construct_params(params)
              expect(response).to have_http_status(:ok)
              expect(task.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
            end

            context 'when responder is not assigned to the ticket' do
              let(:task) { create_ticket_task(ticket_id: ticket.id) }

              it 'renders not found' do
                patch :quick_action, construct_params(params)
                expect(response).to have_http_status(:not_found)
              end
            end
          end

          context 'when scope is member_groups' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
            let(:task) { create_ticket_task(ticket_id: ticket.id, group_id: group.id) }
            let(:group_id) { group.id }

            it 'updates the task status' do
              patch :quick_action, construct_params(params)
              expect(response).to have_http_status(:ok)
              expect(task.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
            end

            context 'when group is not assigned to the ticket' do
              let(:task) { create_ticket_task(ticket_id: ticket.id) }

              it 'renders not found' do
                patch :quick_action, construct_params(params)
                expect(response).to have_http_status(:not_found)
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

            it 'renders not found' do
              patch :quick_action, construct_params(params)
              expect(response).to have_http_status(:not_found)
            end
          end

          context 'when scope is specified_groups' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
            let(:task) { create_ticket_task(ticket_id: ticket.id, workspace_id: client.display_id, group_id: group.id) }
            let(:group_id) { group.id }

          end

          context 'when scope is assigned_items' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
            let(:task) { create_ticket_task(ticket_id: ticket.id, workspace_id: client.display_id, owner_id: user.id) }

          end

          context 'when scope is member_groups' do
            let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
            let(:task) { create_ticket_task(ticket_id: ticket.id, workspace_id: client.display_id, group_id: group.id) }
            let(:group_id) { group.id }

          end
        end
      end
    end
  end


  describe '#index' do
    shared_examples 'workspace multi select filter' do
      before do
        allow_any_instance_of(Account).to(receive(:ola_policy_enabled?).and_return(false))
        allow_any_instance_of(Workspace).to receive(:priority_matrix_values_from_cache).and_return(Account.current.priority_matrix_values_from_cache)
        @account.enable_msp_ws_multi_select!
      end

      after do
        @account.clear_msp_ws_multi_select!
      end

      let(:task_count) { 3 }
      let(:workspaces) { Array.new(task_count) { create_workspaces(template_type: Workspace::TEMPLATE_TYPE[:global]) } }
      let(:query_hash) do
        [
          {
            condition: 'workspace_id',
            operator: 'is_in',
            type: 'default',
            value: workspaces.map { |ws| { id: ws.display_id.to_s } }
          },
          {
            condition: 'taskable_type',
            operator: 'is_in',
            type: 'default',
            value: [FormService::Constants::FORM_MODULES[:ticket_task].to_s]
          }
        ].to_json
      end
      let(:it_supervisor_role) { @account.roles.find_by(name: Itil::RolesConstants::IT_SUPERVISOR_ROLE_NAME) }
      let(:ws_info) do
        {
          workspace_info: [],
          role: it_supervisor_role.id
        }
      end
      let(:agent) { add_test_agent(@account, ws_info) }

      before do
        workspaces.each do |workspace|
          ticket = create_ticket(workspace_id: workspace.display_id)
          create_ticket_task(ticket_id: ticket.id, workspace_id: workspace.display_id)
          ws_info[:workspace_info] << { workspace_id: workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: it_supervisor_role.id }] }
        end
      end

      it 'should return all tasks for the account' do
        login_as(agent)
        agent.clear_privileged_workspaces_cache
        get :index, params: controller_params(query_hash: query_hash)[:params]
        expect(response).to have_http_status(:ok)
        expect(parsed_response['tasks'].size).to eq(task_count)
      end
    end

    context 'when account is in ITSM' do
      context 'when msp_ws_multi_select is enabled' do
        include_examples 'workspace multi select filter'

        context 'when agent does not have access to one of the workspaces' do
          before do
            ws_info[:workspace_info].delete_at(0)
            login_as(agent)
          end
          let(:expected_task_count) { task_count - 1 }

          it 'should return all tasks for the account' do
            get :index, params: controller_params(query_hash: query_hash)[:params]
            expect(response).to have_http_status(:ok)
            expect(parsed_response['tasks'].size).to eq(expected_task_count)
          end
        end
      end

      context 'when due_by filter is applied in task list view' do
        let(:query_hash) do
          [
            {
              condition: 'taskable_type',
              operator: 'is_in',
              type: 'default',
              value: [Task::FilterConstants::FILTER_ALL_PARENT_TYPES.to_s]
            },
            {
              condition: 'due_date',
              operator: 'due_by_op',
              type: 'default',
              value: Task::ApiTasksContants::DUE_BY_TYPES_KEYS_BY_TOKEN[:upcoming].to_s
            }
          ].to_json
        end
        let(:workspace) { create_workspaces(template_type: Workspace::TEMPLATE_TYPE[:global]) }
        let(:ticket) { create_ticket(workspace_id: workspace.display_id) }
        let(:ticket_task) { create_ticket_task(ticket_id: ticket.id, workspace_id: workspace.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open]) }

        before do
          stub_private_api
          login_as(@agent)
        end

        it 'should filter the tasks that has upcoming due by date from all parent types' do
          get :index, params: controller_params(query_hash: query_hash)[:params]
          expect(response).to have_http_status(:ok)
        end
      end
    end

    context 'when account is in MSP', account_mode: :msp do
      before do
        @account.enable_msp_ws_multi_select!
      end

      after do
        @account.clear_msp_ws_multi_select!
      end

      context 'multi select filter' do
        include_examples 'workspace multi select filter'
      end

      context 'workspace_id filter (is / is_in with id and string variants)' do
        shared_examples 'workspace_id filter variations' do |operator, value|
          context "when operator is #{operator} and value is #{value}" do
            let!(:ticket) { create_ticket }
            let!(:tasks) { Array.new(2) { create_ticket_task(ticket_id: ticket.id) } }

            let(:query_hash) do
              [
                {
                  condition: 'workspace_id',
                  operator: operator,
                  type: 'default',
                  value: value
                },
                {
                  condition: 'taskable_type',
                  operator: 'is_in',
                  type: 'default',
                  value: [FormService::Constants::FORM_MODULES[:ticket_task].to_s]
                },
                {
                  condition: 'parent_workspace_id',
                  operator: operator,
                  type: 'default',
                  value: value
                }
              ].to_json
            end

            it 'filters tasks by workspace_id' do
              get :index, params: controller_params(query_hash: query_hash)[:params]
              expect(response).to have_http_status(:ok)
              expect(parsed_response['tasks'].size).to eq(tasks.size)
            end
          end
        end

        include_examples 'workspace_id filter variations', 'is', Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
        include_examples 'workspace_id filter variations', 'is', Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s
        include_examples 'workspace_id filter variations', 'is', [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
        include_examples 'workspace_id filter variations', 'is', [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s]
        include_examples 'workspace_id filter variations', 'is', [{ id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s }]
        include_examples 'workspace_id filter variations', 'is', [ActionController::Parameters.new(id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s)]
        include_examples 'workspace_id filter variations', 'is_in', Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
        include_examples 'workspace_id filter variations', 'is_in', Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s
        include_examples 'workspace_id filter variations', 'is_in', [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
        include_examples 'workspace_id filter variations', 'is_in', [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s]
        include_examples 'workspace_id filter variations', 'is_in', [{ id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s }]
        include_examples 'workspace_id filter variations', 'is_in', [ActionController::Parameters.new(id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s)]
      end

      context 'when msp_client_acl flag is enabled' do
        let(:client1) { create_client }
        let(:client2) { create_client }
        let(:agent_role) { create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:manage_tickets]) }
        let(:group1) { create_group(@account, {workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}) }
        let(:group2) { create_group(@account, {workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}) }
        let(:query_hash) do
          [
            {
              condition: 'taskable_type',
              operator: 'is_in',
              type: 'default',
              value: [FormService::Constants::FORM_MODULES[:ticket_task].to_s]
            }
          ].to_json
        end

        before do
          allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)
          allow(User).to receive(:current).and_return(agent1)
        end

        context 'when agent has entire helpdesk access' do
          let!(:agent1) { add_test_agent(@account, { role: agent_role.id, user_roles_attributes: [{ role_id: agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'], workspace_id: client1.display_id }] }) }
          let!(:task1) { create_ticket_task(ticket_id: create_ticket(workspace_id: client1.display_id).id, workspace_id: client1.display_id) }
          let!(:task2) { create_ticket_task(ticket_id: create_ticket(workspace_id: client2.display_id).id, workspace_id: client2.display_id) }

          it 'should list tasks only from workspaces assigned to the agent', testID: %w(61777223 61777272) do
            get :index, params: controller_params(query_hash: query_hash)[:params]
            expect(response).to have_http_status(:ok)
            expect(parsed_response['tasks'].size).to be_eql(1)
          end
        end

        context 'when agent has member groups access' do
          let(:ws_info1) do
            {
              workspace_info: [
                { workspace_id: client1.display_id, observer_of: [], member_of: [group1.id], roles: [{ role_id: agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups']  }] }
              ]
            }
          end
          let!(:agent1) { add_test_agent(@account, ws_info1) }
          let!(:task1) { create_ticket_task(ticket_id: create_ticket({workspace_id: client1.display_id}).id, group_id: group1.id, workspace_id: client1.display_id) }
          let!(:task2) { create_ticket_task(ticket_id: create_ticket({workspace_id: client1.display_id}).id, group_id: group2.id, workspace_id: client1.display_id) }

          it 'should list tasks if agent is part of the group', testID: %w(61777223 61777272) do
            get :index, params: controller_params(query_hash: query_hash)[:params]
            expect(response).to have_http_status(:ok)
            expect(parsed_response['tasks'].size).to be_eql(1)
          end
        end

        context 'when agent has specified groups access' do
          let(:ws_info1) do
            {
              workspace_info: [
                { workspace_id: client1.display_id, observer_of: [], member_of: [group1.id], roles: [{ role_id: agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['specified_groups'], group_id: group1.id }] }
              ]
            }
          end
          let!(:agent1) { add_test_agent(@account, ws_info1) }
          let!(:task1) { create_ticket_task(ticket_id: create_ticket({workspace_id: client1.display_id}).id, group_id: group1.id, workspace_id: client1.display_id) }
          let!(:task2) { create_ticket_task(ticket_id: create_ticket({workspace_id: client1.display_id}).id, group_id: group2.id, workspace_id: client1.display_id) }

          it 'should list tasks if agent is part of the group', testID: %w(61777223 61777272) do
            get :index, params: controller_params(query_hash: query_hash)[:params]
            expect(response).to have_http_status(:ok)
            expect(parsed_response['tasks'].size).to be_eql(1)
          end
        end

        context 'when agent has assigned items access' do
          let(:ws_info1) do
            {
              workspace_info: [
                { workspace_id: client1.display_id, observer_of: [], member_of: [], roles: [{ role_id: agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'] }] }
              ]
            }
          end
          let!(:agent1) { add_test_agent(@account, ws_info1) }
          let!(:agent2) { add_test_agent(@account, ws_info1) }
          let!(:task1) { create_ticket_task(ticket_id: create_ticket({workspace_id: client1.display_id}).id, owner_id: agent1.id, workspace_id: client1.display_id) }
          let!(:task2) { create_ticket_task(ticket_id: create_ticket({workspace_id: client1.display_id}).id, owner_id: agent2.id, workspace_id: client1.display_id) }

          it 'should list tasks if agent is assigned', testID: %w(61777223 61777272) do
            get :index, params: controller_params(query_hash: query_hash)[:params]
            expect(response).to have_http_status(:ok)
            expect(parsed_response['tasks'].size).to be_eql(1)
          end
        end
      end

      context 'when due_by filter is applied in task list view' do
        let(:query_hash) do
          [
            {
              condition: 'taskable_type',
              operator: 'is_in',
              type: 'default',
              value: taskable_type
            },
            {
              condition: 'status',
              operator: 'is_in',
              type: 'default',
              value: %w[1 0]
            },
            {
              condition: 'due_date',
              operator: 'due_by_op',
              type: 'default',
              value: Task::ApiTasksContants::DUE_BY_TYPES_KEYS_BY_TOKEN[:upcoming].to_s
            }
          ].to_json
        end
        let(:ticket) { create_ticket(workspace_id: client.display_id) }
        let(:ticket_task) { create_ticket_task(ticket_id: ticket.id, workspace_id: client.display_id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open]) }

        before do
          stub_private_api
          login_as(@agent)
        end

        context 'when taskable_type is supported and filter all parent types' do
          let(:taskable_type) { [Task::FilterConstants::FILTER_ALL_PARENT_TYPES.to_s] }

          it 'should filter the tasks that has upcoming due by date from all parent types' do
            expect(Task::Status).to receive(:fetch_unresolved_status_ids).with(:ticket).at_least(:once).and_call_original
            get :index, params: controller_params(query_hash: query_hash)[:params]
            expect(response).to have_http_status(:ok)
          end
        end

        context 'when taskable_type is supported and filter only ticket parent type' do
          let(:taskable_type) { [5.to_s] }

          it 'should filter the tasks that has upcoming due by date from all parent types' do
            get :index, params: controller_params(query_hash: query_hash)[:params]
            expect(response).to have_http_status(:ok)
          end
        end

        context 'when taskable_type is not supported' do
          let(:taskable_type) { [7.to_s] }

          it 'should render query hash invalid error' do
            get :index, params: controller_params(query_hash: query_hash)[:params]
            expect(response).to have_http_status(:bad_request)
            expect(parsed_response['errors'].first['field']).to eq('query_hash')
            expect(parsed_response['errors'].first['message']).to eq('invalid_value')
          end
        end
      end
    end

    context 'when task_search_enabled is true' do
      before do
        allow_any_instance_of(Account).to receive(:itsm_task_search?).and_return(true)
        @agent.make_current
        stub_private_api
      end

      context 'when from_db is not present' do
        let(:es_filter_obj) { double('TaskEsFilter', filter: [], count: 5, offset: 0, next: nil) }
        let(:filter_builder) { double('EsFilterBuilder', build_execution_params: {}, parent_module_name: 'Task', request_id: 'test-request-id') }

        before do
          allow(Task::Filters::EsFilterBuilder).to receive(:new).and_return(filter_builder)
          allow(Filter::TaskEsFilter).to receive(:new).and_return(es_filter_obj)
        end

        context 'when count_only is true' do
          it 'calls render_task_count_from_es' do
            get :index, params: controller_params(filter: 'my_tasks', only: 'count')[:params]
            expect(response).to have_http_status(:ok)
            expect(parsed_response['tasks']).to eq([])
            expect(parsed_response['count']).to eq(5)
          end
        end

        context 'when count_only is false' do
          it 'calls render_task_data_from_es' do
            get :index, params: controller_params(filter: 'my_tasks')[:params]
            expect(response).to have_http_status(:ok)
            expect(parsed_response['tasks']).to be_an(Array)
            expect(parsed_response['meta']).to be_present
            expect(parsed_response['meta']['count']).to eq(5)
          end
        end

        context 'when ES search fails' do
          before do
            allow(Filter::TaskEsFilter).to receive(:new).and_raise(StandardError.new('ES Error'))
            allow_any_instance_of(Task::TaskListsController).to receive(:load_freshrelease_tasks?).and_return(false)
            allow_any_instance_of(Task::TaskListsController).to receive(:filter_tasks_from_freshrelease).and_return({ count: 0 })
          end

          context 'when count_only is true' do
            it 'falls back to render_task_count' do
              ticket = create_ticket
              create_ticket_task(ticket_id: ticket.id)
              get :index, params: controller_params(filter: 'my_tasks', only: 'count')[:params]
              expect(response).to have_http_status(:ok)
              expect(parsed_response['tasks']).to eq([])
              expect(parsed_response['count']).to be_present
            end
          end

          context 'when count_only is false' do
            it 'falls back to render_tasks_data' do
              ticket = create_ticket
              create_ticket_task(ticket_id: ticket.id)
              get :index, params: controller_params(filter: 'my_tasks')[:params]
              expect(response).to have_http_status(:ok)
              expect(parsed_response['tasks']).to be_an(Array)
            end
          end
        end
      end

      context 'when from_db is present' do
        before do
          ticket = create_ticket
          create_ticket_task(ticket_id: ticket.id)
          allow_any_instance_of(Task::TaskListsController).to receive(:load_freshrelease_tasks?).and_return(false)
          allow_any_instance_of(Task::TaskListsController).to receive(:filter_tasks_from_freshrelease).and_return({ count: 0 })
        end

        context 'when count_only is true' do
          it 'calls render_task_count' do
            get :index, params: controller_params(filter: 'my_tasks', from_db: true, only: 'count')[:params]
            expect(response).to have_http_status(:ok)
            expect(parsed_response['tasks']).to eq([])
            expect(parsed_response['count']).to be_present
          end
        end

        context 'when count_only is false' do
          it 'calls render_tasks_data' do
            get :index, params: controller_params(filter: 'my_tasks', from_db: true)[:params]
            expect(response).to have_http_status(:ok)
            expect(parsed_response['tasks']).to be_an(Array)
          end
        end
      end
    end

    context 'when task_search_enabled is false' do
      before do
        allow_any_instance_of(Account).to receive(:itsm_task_search?).and_return(false)
        @agent.make_current
        stub_private_api
        ticket = create_ticket
        create_ticket_task(ticket_id: ticket.id)
        allow_any_instance_of(Task::TaskListsController).to receive(:load_freshrelease_tasks?).and_return(false)
        allow_any_instance_of(Task::TaskListsController).to receive(:filter_tasks_from_freshrelease).and_return({ count: 0 })
      end

      context 'when count_only is true' do
        it 'calls render_task_count' do
          get :index, params: controller_params(filter: 'my_tasks', only: 'count')[:params]
          expect(response).to have_http_status(:ok)
          expect(parsed_response['tasks']).to eq([])
          expect(parsed_response['count']).to be_present
        end
      end

      context 'when count_only is false ' do
        it 'calls render_tasks_data' do
          get :index, params: controller_params(filter: 'my_tasks')[:params]
          expect(response).to have_http_status(:ok)
          expect(parsed_response['tasks']).to be_an(Array)
        end
      end
    end
  end
end
