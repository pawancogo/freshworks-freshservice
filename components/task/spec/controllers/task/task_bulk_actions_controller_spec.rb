# frozen_string_literal: true

require 'spec_helper'
require Rails.root.join('components/change/spec/helpers/change/change_task_test_helper.rb')
require Rails.root.join('components/problem/spec/helpers/problem/business_rule_test_helper.rb')
require Rails.root.join('components/task/spec/helpers/task/business_rule_test_helper.rb')

RSpec.describe Task::TaskBulkActionsController, type: :controller, v2_controller: true do
  routes { Task::Engine.routes }
  include ControllerTestHelper
  include Ticket::TicketTaskTestHelper
  include Ticket::TicketsTestHelper
  include GroupHelper
  include Itil::ChangeHelper
  include Change::ChangeTaskTestHelper
  include ClientHelper
  include WorkspacesHelper
  include BusinessRuleHelper
  include Task::BusinessRuleTestHelper
  include Itil::ProblemHelper
  include ProblemTaskTestHelper

  before { setup }

  def wrap_cname(params)
    { task_bulk_actions: params }
  end

  RSpec.shared_examples 'bulk assign when agent is part/not part of the workspace' do
    let(:ticket) { create_ticket(workspace_id: workspace.display_id) }
    let(:task) { create_ticket_task(ticket_id: ticket.id, skip_validation: true, workspace_id: workspace.display_id) }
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

    context 'should not bulk updates when the agent does not have access to the workspace' do
      it 'raises partially updated error' do
        put :update_multiple, construct_params({ ids: [task.display_id], owner_id: agent2.id })
        expect(response).to have_http_status(:multi_status)
        expect(parsed_response['success']).to eq('partial')
        expect(parsed_response['total_count']).to eq(1)
        expect(parsed_response['success_count']).to eq(0)
        expect(parsed_response['failed_count']).to eq(1)
        expect(parsed_response['errors'][0]['ids']).to eq([task.display_id])
        expect(parsed_response['errors'][0]['code']).to eq('violated_workspace_items')
        expect(task.reload.owner_id).to eq(nil)
      end

      it 'should bulk update tasks with agent when they are part of workspace' do
        Sidekiq::Testing.inline! do
          put :update_multiple, construct_params({ ids: [task.display_id], owner_id: agent1.id })
        end
        expect(response).to have_http_status(:ok)
        expect(task.reload.owner_id).to eq(agent1.id)
      end
    end
  end

  describe '#bulk_actions' do
    before_all do
      @agent.make_current
      @ticket = create_ticket
      @task = create_ticket_task(ticket_id: @ticket.id, skip_validation: true)
      @group = create_group_with_agents(@account, { agent_list: [@agent.id] })
    end

    before(:each) do
      stub_private_api
    end

    it 'should bulk update tasks with agent/group id' do
      Sidekiq::Testing.inline! do
        put :update_multiple, construct_params({ ids: [@task.display_id], group_id: @group.id, owner_id: @agent.id })
      end
      @task.reload
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(@task.group_id).to be_eql(@group.id)
      expect(@task.owner_id).to be_eql(@agent.id)
    end

    it 'should bulk update tasks with completed status' do
      Sidekiq::Testing.inline! do
        put :update_multiple, construct_params({ ids: [@task.display_id], status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed] })
      end
      @task.reload
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(@task.status).to be_eql(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed])
    end

    it 'should bulk delete tasks' do
      Sidekiq::Testing.inline! do
        delete :delete_multiple, construct_params({ ids: @task.display_id.to_s })
      end
      @task.reload
      expect(response).to have_http_status(204)
      expect(@task.deleted).to be_eql(true)
    end

    it 'should not update for closed ticket tasks' do
      @ticket.status = Helpdesk::TicketStatus.status_keys_by_name(@account)['closed']
      @ticket.save
      Sidekiq::Testing.inline! do
        put :update_multiple, construct_params({ ids: [@task.display_id], group_id: @group.id, owner_id: @agent.id })
      end
      expect(response).to have_http_status(207)
      resp = JSON.parse(response.body)
      expect(resp['failed_count']).to be_eql(1)
      expect(resp['errors'][0]['ids']).to be_eql([@task.display_id])
    end

    it 'should not update unprivileged tasks' do
      allow_any_instance_of(Itil::ItTask).to receive(:editable?).and_return(false)
      Sidekiq::Testing.inline! do
        put :update_multiple, construct_params({ ids: [@task.display_id], group_id: @group.id, owner_id: @agent.id })
      end
      expect(response).to have_http_status(207)
      resp = JSON.parse(response.body)
      expect(resp['failed_count']).to be_eql(1)
      expect(resp['errors'][0]['ids']).to be_eql([@task.display_id])
    end

    it 'should not update unprivileged tasks with access denied format' do
      allow_any_instance_of(Itil::ItTask).to receive(:editable?).and_return(false)
      allow(BulkTaskFailureResponse).to receive(:respond_to?).and_return(false)
      Sidekiq::Testing.inline! do
        put :update_multiple, construct_params({ ids: [@task.display_id], group_id: @group.id, owner_id: @agent.id })
      end
      expect(response).to have_http_status(207)
      resp = JSON.parse(response.body)
      expect(resp['failed_count']).to be_eql(1)
      expect(resp['errors'][0]['ids']).to be_eql([@task.display_id])
    end

    it 'should not bulk delete tasks of a closed ticket' do
      ticket1 = create_ticket
      ticket2 = create_ticket
      task1 = create_ticket_task(ticket_id: ticket1.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], group_id: @group.id, owner_id: @agent.id, skip_validation: true)
      task2 = create_ticket_task(ticket_id: ticket1.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], group_id: @group.id, owner_id: @agent.id, skip_validation: true)
      task3 = create_ticket_task(ticket_id: ticket2.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], group_id: @group.id, owner_id: @agent.id, skip_validation: true)
      task4 = create_ticket_task(ticket_id: ticket2.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], group_id: @group.id, owner_id: @agent.id, skip_validation: true)

      # close ticket
      ticket1.status = ::Ticket::TicketField::TicketStatus::CLOSED
      ticket1.save!

      Sidekiq::Testing.inline! do
        delete :delete_multiple, construct_params({ ids: "#{task1.display_id},#{task2.display_id},#{task3.display_id},#{task4.display_id}" })
      end
      expect(response).to have_http_status(207)
      resp = JSON.parse(response.body)
      expect(resp['failed_count']).to be_eql(2)
      expect(resp['errors'][0]['ids']).to be_eql([task1.display_id, task2.display_id])
    end

    it 'should not bulk delete tasks of a closed change when task sequencing is enabled' do
      change = create_change
      task1 = create_change_task(change_id: change.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], group_id: @group.id, owner_id: @agent.id, skip_validation: true)
      task2 = create_change_task(change_id: change.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], group_id: @group.id, owner_id: @agent.id, skip_validation: true)

      # close change
      change.status = Itil::ChangeConstants::CLOSED
      change.save!(validate: false)

      Sidekiq::Testing.inline! do
        delete :delete_multiple, construct_params({ ids: "#{task1.display_id},#{task2.display_id}" })
      end
      expect(response).to have_http_status(207)
      resp = JSON.parse(response.body)
      expect(resp['failed_count']).to be_eql(2)
      expect(resp['errors'][0]['ids']).to be_eql([task1.display_id, task2.display_id])
    end

    it 'should not bulk update tasks of a closed change when task sequencing is enabled' do
      change = create_change
      task1 = create_change_task(change_id: change.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], group_id: @group.id, owner_id: @agent.id, skip_validation: true)
      task2 = create_change_task(change_id: change.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], group_id: @group.id, owner_id: @agent.id, skip_validation: true)

      # close change
      change.status = Itil::ChangeConstants::CLOSED
      change.save!(validate: false)

      Sidekiq::Testing.inline! do
        put :update_multiple, construct_params({ ids: [task1.display_id, task2.display_id], status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open]})
      end
      expect(response).to have_http_status(207)
      resp = JSON.parse(response.body)
      expect(resp['failed_count']).to be_eql(2)
      expect(resp['errors'][0]['ids']).to be_eql([task1.display_id, task2.display_id])
    end

    it 'should not delete tasks of closed ticket through bulk actions' do
      ticket1 = create_ticket
      ticket2 = create_ticket
      task1 = create_ticket_task(ticket_id: ticket1.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], skip_validation: true)
      task2 = create_ticket_task(ticket_id: ticket1.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], skip_validation: true)
      task3 = create_ticket_task(ticket_id: ticket2.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], skip_validation: true)
      task4 = create_ticket_task(ticket_id: ticket2.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed], skip_validation: true)

      # close ticket
      ticket1.status = ::Ticket::TicketField::TicketStatus::CLOSED
      ticket1.save!

      Task::BulkTaskActions.new.perform({ task_ids: [task1.display_id, task2.display_id, task3.display_id, task4.display_id ], task_params: { deleted: true }, action: :delete_multiple})
      expect(task1.reload.deleted).to be_eql(false)
      expect(task2.reload.deleted).to be_eql(false)
      expect(task3.reload.deleted).to be_eql(true)
      expect(task4.reload.deleted).to be_eql(true)
    end

    context 'when account mode is ITSM' do
      before(:each) do
        stub_private_api
        allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)
      end

      let(:workspace) { Workspace.primary_workspace }
      let(:workspace2) { create_workspace({ primary: false }) }

      it_behaves_like 'bulk assign when agent is part/not part of the workspace', :workspace, :workspace2
    end

    context 'when account mode is MSP', account_mode: :msp do
      before(:each) do
        stub_private_api
        allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)
      end

      let(:workspace) { create_client(state: Workspace::WORKSPACE_STATE[:active]) }
      let(:workspace2) { create_client(state: Workspace::WORKSPACE_STATE[:active]) }

      it_behaves_like 'bulk assign when agent is part/not part of the workspace', :workspace, :workspace2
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
      let(:task1) { create_ticket_task(ticket_id: ticket.id, workspace_id: client.display_id) }
      let(:task2) { create_ticket_task(ticket_id: ticket.id, workspace_id: client.display_id) }
      let(:group_id) { nil }
      let(:workspace_info) { [] }
      let(:params) do
        {
          ids: [task1.display_id, task2.display_id],
          status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress],
          workspace_id: global_workspace_id
        }
      end
      let(:params_delete) do
        {
          ids: "#{task1.display_id},#{task2.display_id}"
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

          it 'bulk updates the tasks' do
            Sidekiq::Testing.inline! do
              put :update_multiple, params: construct_params(params)[:params]
            end
            expect(response).to have_http_status(:ok)
            expect(task1.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
            expect(task2.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
          end

          it 'marks the tasks as deleted' do
            Sidekiq::Testing.inline! do
              delete :delete_multiple, params: construct_params(params_delete)[:params]
            end
            expect(response).to have_http_status(:no_content)
            expect(task1.reload.deleted).to be_truthy
            expect(task2.reload.deleted).to be_truthy
          end
        end

        context 'when scope is specified_groups' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
          let(:task1) { create_ticket_task(ticket_id: ticket.id, workspace_id: client.display_id, group_id: group.id) }
          let(:task2) { create_ticket_task(ticket_id: ticket.id, workspace_id: client.display_id, group_id: group.id) }
          let(:group_id) { group.id }

          it 'bulk updates the tasks' do
            Sidekiq::Testing.inline! do
              put :update_multiple, params: construct_params(params)[:params]
            end
            expect(response).to have_http_status(:ok)
            expect(task1.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
            expect(task2.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
          end

          it 'marks the tasks as deleted' do
            Sidekiq::Testing.inline! do
              delete :delete_multiple, params: construct_params(params_delete)[:params]
            end
            expect(response).to have_http_status(:no_content)
            expect(task1.reload.deleted).to be_truthy
            expect(task2.reload.deleted).to be_truthy
          end

          context 'when group is not assigned to the task' do
            let(:task1) { create_ticket_task(ticket_id: ticket.id, workspace_id: client.display_id) }
            let(:task2) { create_ticket_task(ticket_id: ticket.id, workspace_id: client.display_id) }

            it 'renders multi status for update_multiple' do
              put :update_multiple, params: construct_params(params)[:params]
              expect(response).to have_http_status(:multi_status)
              expect(parsed_response['failed_count']).to eq(params[:ids].size)
              expect(parsed_response['errors'][0]['ids']).to include(task1.display_id, task2.display_id)
              expect(parsed_response['errors'][0]['code']).to eq('access_denied')
            end

            it 'renders multi status for delete_multiple' do
              delete :delete_multiple, params: construct_params(params_delete)[:params]
              expect(response).to have_http_status(:multi_status)
              expect(parsed_response['failed_count']).to eq(params[:ids].size)
              expect(parsed_response['errors'][0]['ids']).to include(task1.display_id, task2.display_id)
              expect(parsed_response['errors'][0]['code']).to eq('access_denied')
            end
          end
        end

        context 'when scope is assigned_items' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
          let(:task1) { create_ticket_task(ticket_id: ticket.id, workspace_id: client.display_id, owner_id: user.id) }
          let(:task2) { create_ticket_task(ticket_id: ticket.id, workspace_id: client.display_id, owner_id: user.id) }

          it 'bulk updates the tasks' do
            Sidekiq::Testing.inline! do
              put :update_multiple, params: construct_params(params)[:params]
            end
            expect(response).to have_http_status(:ok)
            expect(task1.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
            expect(task2.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
          end

          it 'marks the tasks as deleted' do
            Sidekiq::Testing.inline! do
              delete :delete_multiple, params: construct_params(params_delete)[:params]
            end
            expect(response).to have_http_status(:no_content)
            expect(task1.reload.deleted).to be_truthy
            expect(task2.reload.deleted).to be_truthy
          end

          context 'when owner is not assigned to the task' do
            let(:task1) { create_ticket_task(ticket_id: ticket.id, workspace_id: client.display_id) }
            let(:task2) { create_ticket_task(ticket_id: ticket.id, workspace_id: client.display_id) }

            it 'renders multi status for update_multiple' do
              put :update_multiple, params: construct_params(params)[:params]
              expect(response).to have_http_status(:multi_status)
              expect(parsed_response['failed_count']).to eq(params[:ids].size)
              expect(parsed_response['errors'][0]['ids']).to include(task1.display_id, task2.display_id)
              expect(parsed_response['errors'][0]['code']).to eq('access_denied')
            end

            it 'renders multi status for delete_multiple' do
              delete :delete_multiple, params: construct_params(params_delete)[:params]
              expect(response).to have_http_status(:multi_status)
              expect(parsed_response['failed_count']).to eq(params[:ids].size)
              expect(parsed_response['errors'][0]['ids']).to include(task1.display_id, task2.display_id)
              expect(parsed_response['errors'][0]['code']).to eq('access_denied')
            end
          end
        end

        context 'when scope is member_groups' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
          let(:task1) { create_ticket_task(ticket_id: ticket.id, workspace_id: client.display_id, group_id: group.id) }
          let(:task2) { create_ticket_task(ticket_id: ticket.id, workspace_id: client.display_id, group_id: group.id) }
          let(:group_id) { group.id }

          it 'bulk updates the tasks' do
            Sidekiq::Testing.inline! do
              put :update_multiple, params: construct_params(params)[:params]
            end
            expect(response).to have_http_status(:ok)
            expect(task1.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
            expect(task2.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
          end

          it 'marks the tasks as deleted' do
            Sidekiq::Testing.inline! do
              delete :delete_multiple, params: construct_params(params_delete)[:params]
            end
            expect(response).to have_http_status(:no_content)
            expect(task1.reload.deleted).to be_truthy
            expect(task2.reload.deleted).to be_truthy
          end

          context 'when group is not assigned to the task' do
            let(:task1) { create_ticket_task(ticket_id: ticket.id, workspace_id: client.display_id) }
            let(:task2) { create_ticket_task(ticket_id: ticket.id, workspace_id: client.display_id) }

            it 'renders multi status for update_multiple' do
              put :update_multiple, params: construct_params(params)[:params]
              expect(response).to have_http_status(:multi_status)
              expect(parsed_response['failed_count']).to eq(params[:ids].size)
              expect(parsed_response['errors'][0]['ids']).to include(task1.display_id, task2.display_id)
              expect(parsed_response['errors'][0]['code']).to eq('access_denied')
            end

            it 'renders multi status for delete_multiple' do
              delete :delete_multiple, params: construct_params(params_delete)[:params]
              expect(response).to have_http_status(:multi_status)
              expect(parsed_response['failed_count']).to eq(params[:ids].size)
              expect(parsed_response['errors'][0]['ids']).to include(task1.display_id, task2.display_id)
              expect(parsed_response['errors'][0]['code']).to eq('access_denied')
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

          it 'bulk updates the tasks' do
            Sidekiq::Testing.inline! do
              put :update_multiple, params: construct_params(params)[:params]
            end
            expect(response).to have_http_status(:ok)
            expect(task1.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
            expect(task2.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
          end

          it 'marks the tasks as deleted' do
            Sidekiq::Testing.inline! do
              delete :delete_multiple, params: construct_params(params_delete)[:params]
            end
            expect(response).to have_http_status(:no_content)
            expect(task1.reload.deleted).to be_truthy
            expect(task2.reload.deleted).to be_truthy
          end
        end

        context 'when scope is specified_groups' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
          let(:task1) { create_ticket_task(ticket_id: ticket.id, workspace_id: client.display_id, group_id: group.id) }
          let(:task2) { create_ticket_task(ticket_id: ticket.id, workspace_id: client.display_id, group_id: group.id) }
          let(:group_id) { group.id }

          it 'bulk updates the tasks' do
            Sidekiq::Testing.inline! do
              put :update_multiple, params: construct_params(params)[:params]
            end
            expect(response).to have_http_status(:ok)
            expect(task1.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
            expect(task2.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
          end

          it 'marks the tasks as deleted' do
            Sidekiq::Testing.inline! do
              delete :delete_multiple, params: construct_params(params_delete)[:params]
            end
            expect(response).to have_http_status(:no_content)
            expect(task1.reload.deleted).to be_truthy
            expect(task2.reload.deleted).to be_truthy
          end

          context 'when group is not assigned to the task' do
            let(:task1) { create_ticket_task(ticket_id: ticket.id, workspace_id: client.display_id) }
            let(:task2) { create_ticket_task(ticket_id: ticket.id, workspace_id: client.display_id) }

            it 'renders multi status for update_multiple' do
              put :update_multiple, params: construct_params(params)[:params]
              expect(response).to have_http_status(:multi_status)
              expect(parsed_response['failed_count']).to eq(params[:ids].size)
              expect(parsed_response['errors'][0]['ids']).to include(task1.display_id, task2.display_id)
              expect(parsed_response['errors'][0]['code']).to eq('access_denied')
            end

            it 'renders multi status for delete_multiple' do
              delete :delete_multiple, params: construct_params(params_delete)[:params]
              expect(response).to have_http_status(:multi_status)
              expect(parsed_response['failed_count']).to eq(params[:ids].size)
              expect(parsed_response['errors'][0]['ids']).to include(task1.display_id, task2.display_id)
              expect(parsed_response['errors'][0]['code']).to eq('access_denied')
            end
          end
        end

        context 'when scope is assigned_items' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
          let(:task1) { create_ticket_task(ticket_id: ticket.id, workspace_id: client.display_id, owner_id: user.id) }
          let(:task2) { create_ticket_task(ticket_id: ticket.id, workspace_id: client.display_id, owner_id: user.id) }

          it 'bulk updates the tasks' do
            Sidekiq::Testing.inline! do
              put :update_multiple, params: construct_params(params)[:params]
            end
            expect(response).to have_http_status(:ok)
            expect(task1.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
            expect(task2.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
          end

          it 'marks the tasks as deleted' do
            Sidekiq::Testing.inline! do
              delete :delete_multiple, params: construct_params(params_delete)[:params]
            end
            expect(response).to have_http_status(:no_content)
            expect(task1.reload.deleted).to be_truthy
            expect(task2.reload.deleted).to be_truthy
          end

          context 'when owner is not assigned to the task' do
            let(:task1) { create_ticket_task(ticket_id: ticket.id, workspace_id: client.display_id) }
            let(:task2) { create_ticket_task(ticket_id: ticket.id, workspace_id: client.display_id) }

            it 'renders multi status for update_multiple' do
              put :update_multiple, params: construct_params(params)[:params]
              expect(response).to have_http_status(:multi_status)
              expect(parsed_response['failed_count']).to eq(params[:ids].size)
              expect(parsed_response['errors'][0]['ids']).to include(task1.display_id, task2.display_id)
              expect(parsed_response['errors'][0]['code']).to eq('access_denied')
            end

            it 'renders multi status for delete_multiple' do
              delete :delete_multiple, params: construct_params(params_delete)[:params]
              expect(response).to have_http_status(:multi_status)
              expect(parsed_response['failed_count']).to eq(params[:ids].size)
              expect(parsed_response['errors'][0]['ids']).to include(task1.display_id, task2.display_id)
              expect(parsed_response['errors'][0]['code']).to eq('access_denied')
            end
          end
        end

        context 'when scope is member_groups' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
          let(:task1) { create_ticket_task(ticket_id: ticket.id, workspace_id: client.display_id, group_id: group.id) }
          let(:task2) { create_ticket_task(ticket_id: ticket.id, workspace_id: client.display_id, group_id: group.id) }
          let(:group_id) { group.id }

          it 'bulk updates the tasks' do
            Sidekiq::Testing.inline! do
              put :update_multiple, params: construct_params(params)[:params]
            end
            expect(response).to have_http_status(:ok)
            expect(task1.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
            expect(task2.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
          end

          it 'marks the tasks as deleted' do
            Sidekiq::Testing.inline! do
              delete :delete_multiple, params: construct_params(params_delete)[:params]
            end
            expect(response).to have_http_status(:no_content)
            expect(task1.reload.deleted).to be_truthy
            expect(task2.reload.deleted).to be_truthy
          end

          context 'when group is not assigned to the task' do
            let(:task1) { create_ticket_task(ticket_id: ticket.id, workspace_id: client.display_id) }
            let(:task2) { create_ticket_task(ticket_id: ticket.id, workspace_id: client.display_id) }

            it 'renders multi status for update_multiple' do
              put :update_multiple, params: construct_params(params)[:params]
              expect(response).to have_http_status(:multi_status)
              expect(parsed_response['failed_count']).to eq(params[:ids].size)
              expect(parsed_response['errors'][0]['ids']).to include(task1.display_id, task2.display_id)
              expect(parsed_response['errors'][0]['code']).to eq('access_denied')
            end

            it 'renders multi status for delete_multiple' do
              delete :delete_multiple, params: construct_params(params_delete)[:params]
              expect(response).to have_http_status(:multi_status)
              expect(parsed_response['failed_count']).to eq(params[:ids].size)
              expect(parsed_response['errors'][0]['ids']).to include(task1.display_id, task2.display_id)
              expect(parsed_response['errors'][0]['code']).to eq('access_denied')
            end
          end
        end
      end

      context "when user has access to task's client" do
        let(:user_role_attributes) do
          [
            { role_id: role.id, workspace_id: client.display_id, assignment_scope: scope }
          ]
        end

        context 'when scope is entire_helpdesk' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:gl] }

          it 'bulk updates the tasks' do
            Sidekiq::Testing.inline! do
              put :update_multiple, params: construct_params(params)[:params]
            end
            expect(response).to have_http_status(:ok)
            expect(task1.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
            expect(task2.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
          end

          it 'marks the tasks as deleted' do
            Sidekiq::Testing.inline! do
              delete :delete_multiple, params: construct_params(params_delete)[:params]
            end
            expect(response).to have_http_status(:no_content)
            expect(task1.reload.deleted).to be_truthy
            expect(task2.reload.deleted).to be_truthy
          end
        end

        context 'when scope is specified_groups' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
          let(:task1) { create_ticket_task(ticket_id: ticket.id, workspace_id: client.display_id, group_id: group.id) }
          let(:task2) { create_ticket_task(ticket_id: ticket.id, workspace_id: client.display_id, group_id: group.id) }
          let(:group_id) { group.id }

          it 'bulk updates the tasks' do
            Sidekiq::Testing.inline! do
              put :update_multiple, params: construct_params(params)[:params]
            end
            expect(response).to have_http_status(:ok)
            expect(task1.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
            expect(task2.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
          end

          it 'marks the tasks as deleted' do
            Sidekiq::Testing.inline! do
              delete :delete_multiple, params: construct_params(params_delete)[:params]
            end
            expect(response).to have_http_status(:no_content)
            expect(task1.reload.deleted).to be_truthy
            expect(task2.reload.deleted).to be_truthy
          end

          context 'when group is not assigned to the task' do
            let(:task1) { create_ticket_task(ticket_id: ticket.id, workspace_id: client.display_id) }
            let(:task2) { create_ticket_task(ticket_id: ticket.id, workspace_id: client.display_id) }

            it 'renders multi status for update_multiple' do
              put :update_multiple, params: construct_params(params)[:params]
              expect(response).to have_http_status(:multi_status)
              expect(parsed_response['failed_count']).to eq(params[:ids].size)
              expect(parsed_response['errors'][0]['ids']).to include(task1.display_id, task2.display_id)
              expect(parsed_response['errors'][0]['code']).to eq('access_denied')
            end

            it 'renders multi status for delete_multiple' do
              delete :delete_multiple, params: construct_params(params_delete)[:params]
              expect(response).to have_http_status(:multi_status)
              expect(parsed_response['failed_count']).to eq(params[:ids].size)
              expect(parsed_response['errors'][0]['ids']).to include(task1.display_id, task2.display_id)
              expect(parsed_response['errors'][0]['code']).to eq('access_denied')
            end
          end
        end

        context 'when scope is assigned_items' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }
          let(:task1) { create_ticket_task(ticket_id: ticket.id, workspace_id: client.display_id, owner_id: user.id) }
          let(:task2) { create_ticket_task(ticket_id: ticket.id, workspace_id: client.display_id, owner_id: user.id) }

          it 'bulk updates the tasks' do
            Sidekiq::Testing.inline! do
              put :update_multiple, params: construct_params(params)[:params]
            end
            expect(response).to have_http_status(:ok)
            expect(task1.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
            expect(task2.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
          end

          it 'marks the tasks as deleted' do
            Sidekiq::Testing.inline! do
              delete :delete_multiple, params: construct_params(params_delete)[:params]
            end
            expect(response).to have_http_status(:no_content)
            expect(task1.reload.deleted).to be_truthy
            expect(task2.reload.deleted).to be_truthy
          end

          context 'when owner is not assigned to the task' do
            let(:task1) { create_ticket_task(ticket_id: ticket.id, workspace_id: client.display_id) }
            let(:task2) { create_ticket_task(ticket_id: ticket.id, workspace_id: client.display_id) }

            it 'renders multi status for update_multiple' do
              put :update_multiple, params: construct_params(params)[:params]
              expect(response).to have_http_status(:multi_status)
              expect(parsed_response['failed_count']).to eq(params[:ids].size)
              expect(parsed_response['errors'][0]['ids']).to include(task1.display_id, task2.display_id)
              expect(parsed_response['errors'][0]['code']).to eq('access_denied')
            end

            it 'renders multi status for delete_multiple' do
              delete :delete_multiple, params: construct_params(params_delete)[:params]
              expect(response).to have_http_status(:multi_status)
              expect(parsed_response['failed_count']).to eq(params[:ids].size)
              expect(parsed_response['errors'][0]['ids']).to include(task1.display_id, task2.display_id)
              expect(parsed_response['errors'][0]['code']).to eq('access_denied')
            end
          end
        end

        context 'when scope is member_groups' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
          let(:task1) { create_ticket_task(ticket_id: ticket.id, workspace_id: client.display_id, group_id: group.id) }
          let(:task2) { create_ticket_task(ticket_id: ticket.id, workspace_id: client.display_id, group_id: group.id) }
          let(:group_id) { group.id }

          it 'bulk updates the tasks' do
            Sidekiq::Testing.inline! do
              put :update_multiple, params: construct_params(params)[:params]
            end
            expect(response).to have_http_status(:ok)
            expect(task1.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
            expect(task2.reload.status).to eq(Itil::ItTask::STATUS_KEYS_BY_TOKEN[:inprogress])
          end

          it 'marks the tasks as deleted' do
            Sidekiq::Testing.inline! do
              delete :delete_multiple, params: construct_params(params_delete)[:params]
            end
            expect(response).to have_http_status(:no_content)
            expect(task1.reload.deleted).to be_truthy
            expect(task2.reload.deleted).to be_truthy
          end

          context 'when group is not assigned to the task' do
            let(:task1) { create_ticket_task(ticket_id: ticket.id, workspace_id: client.display_id) }
            let(:task2) { create_ticket_task(ticket_id: ticket.id, workspace_id: client.display_id) }

            it 'renders multi status for update_multiple' do
              put :update_multiple, params: construct_params(params)[:params]
              expect(response).to have_http_status(:multi_status)
              expect(parsed_response['failed_count']).to eq(params[:ids].size)
              expect(parsed_response['errors'][0]['ids']).to include(task1.display_id, task2.display_id)
              expect(parsed_response['errors'][0]['code']).to eq('access_denied')
            end

            it 'renders multi status for delete_multiple' do
              delete :delete_multiple, params: construct_params(params_delete)[:params]
              expect(response).to have_http_status(:multi_status)
              expect(parsed_response['failed_count']).to eq(params[:ids].size)
              expect(parsed_response['errors'][0]['ids']).to include(task1.display_id, task2.display_id)
              expect(parsed_response['errors'][0]['code']).to eq('access_denied')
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

          it 'renders multi status for update_multiple' do
            put :update_multiple, params: construct_params(params)[:params]
            expect(response).to have_http_status(:multi_status)
            expect(parsed_response['failed_count']).to eq(params[:ids].size)
            expect(parsed_response['errors'][0]['ids']).to include(task1.display_id, task2.display_id)
            expect(parsed_response['errors'][0]['code']).to eq('access_denied')
          end

          it 'renders multi status for delete_multiple' do
            delete :delete_multiple, params: construct_params(params_delete)[:params]
            expect(response).to have_http_status(:multi_status)
            expect(parsed_response['failed_count']).to eq(params[:ids].size)
            expect(parsed_response['errors'][0]['ids']).to include(task1.display_id, task2.display_id)
            expect(parsed_response['errors'][0]['code']).to eq('access_denied')
          end
        end

        context 'when scope is specified_groups' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:spec_g] }
          let(:group_id) { group.id }

          it 'renders multi status for update_multiple' do
            put :update_multiple, params: construct_params(params)[:params]
            expect(response).to have_http_status(:multi_status)
            expect(parsed_response['failed_count']).to eq(params[:ids].size)
            expect(parsed_response['errors'][0]['ids']).to include(task1.display_id, task2.display_id)
            expect(parsed_response['errors'][0]['code']).to eq('access_denied')
          end

          it 'renders multi status for delete_multiple' do
            delete :delete_multiple, params: construct_params(params_delete)[:params]
            expect(response).to have_http_status(:multi_status)
            expect(parsed_response['failed_count']).to eq(params[:ids].size)
            expect(parsed_response['errors'][0]['ids']).to include(task1.display_id, task2.display_id)
            expect(parsed_response['errors'][0]['code']).to eq('access_denied')
          end
        end

        context 'when scope is assigned_items' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:res] }

          it 'renders multi status for update_multiple' do
            put :update_multiple, params: construct_params(params)[:params]
            expect(response).to have_http_status(:multi_status)
            expect(parsed_response['failed_count']).to eq(params[:ids].size)
            expect(parsed_response['errors'][0]['ids']).to include(task1.display_id, task2.display_id)
            expect(parsed_response['errors'][0]['code']).to eq('access_denied')
          end

          it 'renders multi status for delete_multiple' do
            delete :delete_multiple, params: construct_params(params_delete)[:params]
            expect(response).to have_http_status(:multi_status)
            expect(parsed_response['failed_count']).to eq(params[:ids].size)
            expect(parsed_response['errors'][0]['ids']).to include(task1.display_id, task2.display_id)
            expect(parsed_response['errors'][0]['code']).to eq('access_denied')
          end
        end

        context 'when scope is member_groups' do
          let(:scope) { User::TOKEN_MAPPING_BY_KEY[:all_g] }
          let(:group_id) { group.id }

          it 'renders multi status for update_multiple' do
            put :update_multiple, params: construct_params(params)[:params]
            expect(response).to have_http_status(:multi_status)
            expect(parsed_response['failed_count']).to eq(params[:ids].size)
            expect(parsed_response['errors'][0]['ids']).to include(task1.display_id, task2.display_id)
            expect(parsed_response['errors'][0]['code']).to eq('access_denied')
          end

          it 'renders multi status for delete_multiple' do
            delete :delete_multiple, params: construct_params(params_delete)[:params]
            expect(response).to have_http_status(:multi_status)
            expect(parsed_response['failed_count']).to eq(params[:ids].size)
            expect(parsed_response['errors'][0]['ids']).to include(task1.display_id, task2.display_id)
            expect(parsed_response['errors'][0]['code']).to eq('access_denied')
          end
        end
      end
    end
  end

  context 'Task Business Rules' do

    # NOTE: Task-Level Business Rules: BR Unmandate Override test removed
    # The bulk update API does not permit 'title' field updates.
    # Permitted fields for bulk update: ids, status, group_id, owner_id, notify_before, custom_fields
    # If BR unmandate needs to be tested, it should be done via single task update API.

    describe '#render_bulk_action_respone' do
      before do
        setup
        @agent.make_current
        User.current = @agent
        stub_private_api
        ensure_business_rules_enabled
        Account.current.enable_itsm_task_business_rule!
      end

      it 'adds @br_failed_tasks to failed_tasks hash when @br_failed_tasks is present (direct method call)' do
        ticket = create_ticket
        task1 = create_ticket_task(ticket_id: ticket.id, owner_id: @agent.id, skip_validation: true)
        task2 = create_ticket_task(ticket_id: ticket.id, owner_id: @agent.id, skip_validation: true)

        # Set up instance variables needed for the method - ensure @br_failed_tasks has keys
        br_failed_tasks_hash = {}
        br_failed_tasks_hash[task1.display_id] = {}
        br_failed_tasks_hash[task2.display_id] = {}
        controller.instance_variable_set(:@ids, [task1.display_id, task2.display_id])
        controller.instance_variable_set(:@br_failed_tasks, br_failed_tasks_hash)
        allow(controller).to receive(:action_name).and_return(:update_multiple)
        allow(controller).to receive(:render)
        allow(BulkTaskFailureResponse).to receive(:get_bulk_error_response).and_return({ errors: [] })

        # Verify @br_failed_tasks is set and present before calling the method
        expect(controller.instance_variable_get(:@br_failed_tasks)).to eq(br_failed_tasks_hash)
        expect(controller.instance_variable_get(:@br_failed_tasks).present?).to be true
        expect(controller.instance_variable_get(:@br_failed_tasks).keys.size).to eq(2)

        # Call the method with empty hash - it should be modified by the method
        failed_tasks = {}
        initial_failed_count = 0
        controller.send(:render_bulk_action_respone, failed_tasks, initial_failed_count)

        # Verify lines 94-98: @br_failed_tasks should be added to failed_tasks hash
        expect(failed_tasks[:violated_business_rules]).to be_present
        expect(failed_tasks[:violated_business_rules][:ids]).to contain_exactly(task1.display_id, task2.display_id)

        # Verify response_data includes the errors and failed_count is incremented
        response_data = controller.instance_variable_get(:@response_data)
        expect(response_data[:failed_count]).to eq(2)
      end

      it 'does not add @br_failed_tasks when @br_failed_tasks is blank' do
        ticket = create_ticket
        task1 = create_ticket_task(ticket_id: ticket.id, owner_id: @agent.id, skip_validation: true)

        controller.instance_variable_set(:@ids, [task1.display_id])
        controller.instance_variable_set(:@br_failed_tasks, {})
        allow(controller).to receive(:action_name).and_return(:update_multiple)
        allow(controller).to receive(:render)

        failed_tasks = {}
        controller.send(:render_bulk_action_respone, failed_tasks, 0)

        # Verify that violated_business_rules was NOT added when @br_failed_tasks is empty
        expect(failed_tasks[:violated_business_rules]).to be_nil
      end
    end
  end
end
