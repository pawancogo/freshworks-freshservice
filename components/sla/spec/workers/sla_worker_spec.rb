# frozen_string_literal: true

require_relative '../spec_helper'

RSpec.describe Admin::SlaWorker do
  include TicketHelper
  include SlaPoliciesHelper
  include WorkspacesHelper
  include SlaHelper
  include GroupsTestHelper

  setup :activate_authlogic

  before(:each) do
    log_in(@agent)
  end

  it { is_expected.to be_retryable 0 }

  it { is_expected.to be_processed_in :sla }

  describe 'Sla workflow execution' do

     before_all do
       @account.make_current
       @sla_policy = create_v2_sla_policy(@agent)
       @account.sla_policies.reload
     end

     it 'should enqueue sla worker' do
       @account.sla_policies.reload
       Admin::SlaWorker.perform_async({})
       expect(Admin::SlaWorker.jobs.size).to be_eql(1)
       Admin::SlaWorker.clear
       expect(Admin::SlaWorker.jobs.size).to be_eql(0)
     end

     it 'should change isescalated' do
       @account.sla_policies.reload
       ticket = create_ticket
       ticket.sla_policy_id = @sla_policy.id
       ticket.isescalated = false
       ticket.save(validate: false)
       Admin::SlaWorker.new.perform({account_id: @account.id})
     end

     it 'should fetch notified_agents_from_groups' do
      @account.sla_policies.reload
      sla_policy = create_v2_sla_policy(@agent)
      sla_policy.escalations = {
        'response' => {
          '1' => {time: '900', agents_id: ["#{@agent.id}"], 'ag_list' => ["#{@agent.id}"]},
          '2' => {time: '900', agents_id: ["#{@agent.id}"], 'ag_list' => ["#{@agent.id}"]}
        },
        'resolution' => {
          '1' => {time: '900', agents_id: ["#{@agent.id}"], 'ag_list' => ["#{@agent.id}"]},
          '2' => {time: '900', agents_id: ["#{@agent.id}"], 'ag_list' => ["#{@agent.id}"]}
        }
      }
      sla_policy.save!
      sla_worker = Admin::SlaWorker.new
      sla_worker.instance_variable_set(:@notified_agents_from_groups, {"#{@agent.id}" => "#{@agent.id}"})
      sla_worker.safe_send(:notified_agents_from_groups, Account.current, sla_policy)
      response = sla_worker.instance_variable_get(:@notified_agents_from_groups)
      expect(response).to eql({"#{@agent.id}" => "#{@agent.id}"})
    end

     it 'should notify agents from groups for escalation email' do
      @account.make_current
      workspace = Account.current.workspaces.visible.first

      # Create agents
      agent1 = add_test_agent(@account)
      agent2 = add_test_agent(@account)
      agent3 = add_test_agent(@account)

      # Create agent group
      agent_group1 = create_group_with_agents(@account, {name: 'Group 1', agent_list: [agent2.id, agent3.id]})
      agent_group1.observer_notification = true
      agent_group1.save!

      # Create a ticket and assign to agent1
      ticket = create_ticket({responder_id: agent1.id})
      ticket.save!

      # Create SLA policy with escalation to assigned agent and agent group1
      sla_policy = create_v2_sla_policy(@agent)
      sla_policy.escalations = {
        'response' => {
          '1' => {time: '900', agents_id: ["#{agent1.id}"]}
        },
        'resolution' => {
          '1' => {time: '900', agents_id: ["#{agent1.id}"], 'ag_list' => []},
          '2' => {time: '900', agents_id: ["#{agent1.id}"], 'ag_list' => [agent_group1.id]}
        }
      }
      sla_policy.save!

      sla_worker = Admin::SlaWorker.new
      sla_worker.instance_variable_set(:@notified_agents_from_groups, {})
      sla_worker.safe_send(:notified_agents_from_groups, workspace, sla_policy)

      # Check if the instance variable has agents from agent group
      response = sla_worker.instance_variable_get(:@notified_agents_from_groups)
      expect(response).to have_key(agent_group1.id)
      expect(response[agent_group1.id]).to include(agent2.id)
      expect(response[agent_group1.id]).to include(agent3.id)
      expect(response[agent_group1.id].length).to eq(2)
    end

     it 'should notify agents from groups' do
       @account.sla_policies.reload
       ticket = create_ticket
       ticket.sla_policy_id = @sla_policy.id
       ticket.isescalated = false
       ticket.group_id = 1
       ticket.save(validate: false)
       Admin::SlaWorker.new.perform({account_id: @account.id})
     end

     context 'should handle unpicked escalation' do
       before(:each) do
         @account.sla_policies.reload
         @group = @account.groups.first
         @group.assign_time = 1.second.ago.to_fs(:db)
         @group.escalate = @account.users.first
         @group.save
         @test_ticket = create_ticket
         @test_ticket.group_id = @group.id
         @test_ticket.created_at = 1.month.ago.to_fs(:db)
         @test_ticket.updated_at = 1.month.ago.to_fs(:db)
         @test_ticket.sla_policy_id = @sla_policy.id
         @test_ticket.save(validate: false)
         expect(@test_ticket.reload.group_escalated).to be_eql(false)
       end

       it 'should escalate without MSP account' do
         Admin::SlaWorker.new.perform({account_id: @account.id})
       end

       it 'should escalate with MSP account', account_mode: :msp do
         Admin::SlaWorker.new.perform({account_id: @account.id})
       end
     end

     it 'should handle unpicked escalation - but not send email' do
      @account.sla_policies.reload
      group = @account.groups.first
      group.assign_time = 1.second.ago.to_fs(:db)
      group.escalate = nil
      group.save
      ticket = create_ticket
      ticket.group_id = group.id
      ticket.created_at = 1.month.ago.to_fs(:db)
      ticket.updated_at = 1.month.ago.to_fs(:db)
      ticket.sla_policy_id = @sla_policy.id
      ticket.save(validate: false)
      expect(ticket.reload.group_escalated).to be_eql(false)
      Admin::SlaWorker.new.perform({account_id: @account.id})
    ensure
      ticket.destroy
      group.assign_time = nil
      group.escalate = nil
      group.save
    end
   end

  describe 'ESM SLA worker test cases' do

    it 'should test SLA worker with ESM' do
      Account.fetch_by_id(@account.id).make_current
      @account = Account.current
      allow_any_instance_of(User).to receive(:business_team_addon_agent?).and_return(false)

      primary_ws_id = Account.current.workspaces.primary_workspace.display_id
      allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return(@account.ticket_types_from_cache)
      allow_any_instance_of(Workspace).to receive(:priority_matrix_values_from_cache).and_return(PriorityMatrix.find_by(account_id: @account.id))
      add_email_notifications_to_esm
      sla_policy = sla_policy_in_hours(2, {workspace_id: primary_ws_id})
      ticket = create_ticket({workspace_id: primary_ws_id})

      ticket.created_at = 1.month.ago.to_fs(:db)
      ticket.updated_at = 1.month.ago.to_fs(:db)
      ticket.due_by = 10.days.ago.to_fs(:db)
      ticket.frDueBy = 15.days.ago.to_fs(:db)
      ticket.save!

      Admin::SlaWorker.new.perform({})

      Account.current.workspaces.primary_workspace.onhold_and_closed_statuses_from_cache
      remove_email_notifications_from_esm
      ticket.destroy!
      sla_policy.destroy!
    ensure

      Account.fetch_by_id(@account.id).make_current
      @account = Account.current
    end

    def add_email_notifications_to_esm
      email_notifications.each do |email_config|
        email_config.workspace_id = Account.current.workspaces.primary_workspace.display_id
        email_config.save!
      end
    end

    def remove_email_notifications_from_esm
      email_notifications.each do |email_config|
        email_config.workspace_id = nil
        email_config.save!
      end
    end

    def email_notifications
      Account.current.email_notifications.where(notification_type: [
        EmailNotification::RESOLUTION_TIME_SLA_VIOLATION,
        EmailNotification::FIRST_RESPONSE_SLA_VIOLATION,
        EmailNotification::TICKET_UNATTENDED_IN_GROUP
      ])
    end
  end

  describe 'boo_transfer' do
    before_all do
      Account.fetch_by_id(@account.id).make_current
      @account = Account.current
      @agent.make_current
    end

    it 'should test SLA worker with ESM - disable agent notification' do
      allow_any_instance_of(User).to receive(:business_team_addon_agent?).and_return(false)

      @primary_ws_id = Account.current.workspaces.primary_workspace.display_id
      @sla_policy = sla_policy_in_hours(2, {workspace_id: @primary_ws_id})
      @ticket = create_ticket({workspace_id: @primary_ws_id})
      @ticket.created_at = 1.month.ago.to_fs(:db)
      @ticket.updated_at = 1.month.ago.to_fs(:db)
      @ticket.due_by = 10.days.ago.to_fs(:db)
      @ticket.frDueBy = 15.days.ago.to_fs(:db)
      @ticket.save!
      allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return(@account.ticket_types_from_cache)
      allow_any_instance_of(Workspace).to receive(:priority_matrix_values_from_cache).and_return(PriorityMatrix.find_by(account_id: @account.id))
      disable_agent_notification
      add_email_notifications_to_esm
      Admin::SlaWorker.new.perform({})
      Account.current.workspaces.primary_workspace.onhold_and_closed_statuses_from_cache
    ensure
      remove_email_notifications_from_esm
      enable_agent_notification
    end

    it 'should test SLA worker with ESM - without email notifications' do
      allow_any_instance_of(User).to receive(:business_team_addon_agent?).and_return(false)

      @primary_ws_id = Account.current.workspaces.primary_workspace.display_id
      @sla_policy = sla_policy_in_hours(2, {workspace_id: @primary_ws_id})
      @ticket = create_ticket({workspace_id: @primary_ws_id})
      @ticket.created_at = 1.month.ago.to_fs(:db)
      @ticket.updated_at = 1.month.ago.to_fs(:db)
      @ticket.due_by = 10.days.ago.to_fs(:db)
      @ticket.frDueBy = 15.days.ago.to_fs(:db)
      @ticket.save!
      allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return(@account.ticket_types_from_cache)
      allow_any_instance_of(Workspace).to receive(:priority_matrix_values_from_cache).and_return(PriorityMatrix.find_by(account_id: @account.id))
      Admin::SlaWorker.new.perform({})
      Account.current.workspaces.primary_workspace.onhold_and_closed_statuses_from_cache
    ensure
      @ticket.destroy!
      @sla_policy.destroy!

    end

    it 'should test SLA worker with ESM - when sla is not present' do
      allow_any_instance_of(User).to receive(:business_team_addon_agent?).and_return(false)

      @primary_ws_id = Account.current.workspaces.primary_workspace.display_id
      @sla_policy = sla_policy_in_hours(2, {workspace_id: @primary_ws_id})
      @ticket = create_ticket({workspace_id: @primary_ws_id})
      @ticket.created_at = 1.month.ago.to_fs(:db)
      @ticket.updated_at = 1.month.ago.to_fs(:db)
      @ticket.due_by = 10.days.ago.to_fs(:db)
      @ticket.frDueBy = 15.days.ago.to_fs(:db)
      @ticket.save!
      allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return(@account.ticket_types_from_cache)
      allow_any_instance_of(Workspace).to receive(:priority_matrix_values_from_cache).and_return(PriorityMatrix.find_by(account_id: @account.id))
      allow_any_instance_of(Helpdesk::SlaPolicy).to receive(:present?).and_return(false)
      allow_any_instance_of(User).to receive(:business_team_addon_agent?).and_return(false)
      add_email_notifications_to_esm
      Admin::SlaWorker.new.perform({})
      Account.current.workspaces.primary_workspace.onhold_and_closed_statuses_from_cache
    ensure
      remove_email_notifications_from_esm
      @ticket.destroy!
      @sla_policy.destroy!

    end

    context '#perform' do

      it 'should call_executor for each workspaces with esm' do
        object = Admin::SlaWorker.new
        expect(object).to receive(:call_executor).with(Workspace.primary_workspace, { account_id: @account.id }).and_return(true)
        object.perform({ account_id: @account.id })
      end
    end

    context '#call_executor' do
      it 'should call Sla::Executor if module_type is change' do
        object = Admin::SlaWorker.new
        expect(Sla::Executor).to receive(:new).with(current_tenant: @account, options: { account_id: @account.id, module_type: :change }).and_return(double(perform: true))
        object.send(:call_executor, @account, { account_id: @account.id, module_type: :change })
      end

      it 'should call process_sla_notifications if module_type is not change' do
        object = Admin::SlaWorker.new
        expect(object).to receive(:process_sla_notifications).with(@account).and_return(true)
        object.send(:call_executor, @account, { account_id: @account.id })
      end

      it 'should call process_sla_notifications if module_type is ticket' do
        object = Admin::SlaWorker.new
        expect(object).to receive(:process_sla_notifications).with(@account).and_return(true)
        object.send(:call_executor, @account, { account_id: @account.id, module_type: :ticket })
      end

      it 'should call Sla::Executor if module_type is problem' do
        object = Admin::SlaWorker.new
        expect(Sla::Executor).to receive(:new).with(current_tenant: @account, options: { account_id: @account.id, module_type: :problem }).and_return(double(perform: true))
        object.send(:call_executor, @account, { account_id: @account.id, module_type: :problem })
      end
    end

    def enable_agent_notification
      email_notifications.each do |email_config|
        email_config.agent_notification = true
        email_config.save!
      end
    end

    def disable_agent_notification
      email_notifications.each do |email_config|
        email_config.agent_notification = false
        email_config.save!
      end
    end

    def add_email_notifications_to_esm
      email_notifications.each do |email_config|
        email_config.workspace_id = Account.current.workspaces.primary_workspace.display_id
        email_config.save!
      end
    end

    def remove_email_notifications_from_esm
      email_notifications.each do |email_config|
        email_config.workspace_id = nil
        email_config.save!
      end
    end

    def email_notifications
      Account.current.email_notifications.where(notification_type: [
        EmailNotification::RESOLUTION_TIME_SLA_VIOLATION,
        EmailNotification::FIRST_RESPONSE_SLA_VIOLATION,
        EmailNotification::TICKET_UNATTENDED_IN_GROUP
      ])
    end
  end

  describe 'RecurringJobsStatus' do

    let(:active_job) { instance_double('RecurringJobsStatus') }

    before_all do
      @account.make_current
    end

    it 'updates the running job status' do
      job_id = '1234567890'
      allow(@account).to receive(:sla_policies?).and_return(true)
      allow(RecurringJobsStatus).to receive(:update_running).with(account_id: @account.id, job_type: :sla, job_id: job_id).and_return(active_job)
      allow(active_job).to receive(:destroy)
      Admin::SlaWorker.new.perform({'account_id' => @account.id, 'parent_jid' => job_id})
      expect(RecurringJobsStatus).to have_received(:update_running).with(account_id: @account.id, job_type: :sla, job_id: job_id)
    end

    it 'error in update_running' do
      job_id = '1234567890'
      allow(@account).to receive(:sla_policies?).and_return(true)
      allow(RecurringJobsStatus).to receive(:update_running).with(account_id: @account.id, job_type: :sla, job_id: job_id).and_call_original
      allow(RecurringJobsStatus).to receive(:run_on_primary_with_transaction).and_raise(StandardError, 'error')
      allow(active_job).to receive(:destroy)
      Admin::SlaWorker.new.perform({'account_id' => @account.id, 'parent_jid' => job_id})
      expect(RecurringJobsStatus).to have_received(:update_running).with(account_id: @account.id, job_type: :sla, job_id: job_id)
    end

    it 'updates the running job status only if active_job is present' do
      allow(RecurringJobsStatus).to receive(:find_by).with(any_args).and_return(active_job)
      allow(active_job).to receive(:update).with(any_args)
      allow(active_job).to receive(:destroy)
      Admin::SlaWorker.new.perform({account_id: @account.id})
      expect(active_job).to have_received(:update).with(any_args)
    end

    it 'not updates the running job status when active_job is not present' do
      allow(RecurringJobsStatus).to receive(:find_by).with(any_args).and_return(nil)
      allow(active_job).to receive(:update).with(any_args)
      Admin::SlaWorker.new.perform({account_id: @account.id})
      expect(active_job).not_to have_received(:update).with(any_args)
    end

    context 'when an exception is raised' do
      before do
        allow(Account.current).to receive(:workspaces).and_raise(StandardError)
        allow(active_job).to receive(:destroy)
      end

      it 'destroy does not happen if active_job is not present' do
        job_id = '1234567890'
        allow(RecurringJobsStatus).to receive(:update_running).with(account_id: @account.id, job_type: :sla, 'job_id': job_id).and_return(nil)
        expect { Admin::SlaWorker.new.perform({account_id: @account.id, 'parent_jid' => job_id}) }.to raise_error(StandardError)
        expect(active_job).not_to have_received(:destroy)
      end
    end

    context 'when no exception is raised' do
      before do
        allow(@account).to receive(:sla_policies?).and_return(true)
        allow(active_job).to receive(:destroy)
      end

      it 'destroy does not happen if active_job is not present' do
        job_id = '1234567890'
        allow(RecurringJobsStatus).to receive(:update_running).with(account_id: @account.id, job_type: :sla, 'job_id': job_id).and_return(nil)
        Admin::SlaWorker.new.perform({account_id: @account.id, 'parent_jid' => job_id})
        expect(active_job).not_to have_received(:destroy)
      end
    end
  end
end
