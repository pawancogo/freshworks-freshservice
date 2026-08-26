# frozen_string_literal: true
require 'spec_helper'
require Rails.root.join('spec/app/workers/workflow/shared_examples/base_executor_spec.rb')
RSpec.describe Workflow::Scheduled::TicketExecutor do

  include TicketHelper
  include WorkflowsHelper
  include Workflow::FunctionalDataUtil
  include ScheduledWorkflowHelper
  include GroupHelper

  include_examples :BaseExecutor, { module_name: 'ticket' }
  include_examples :ScheduledWorkflowBehavioral, { module_name: 'ticket' }

  setup :activate_authlogic
  module_id = Workflow::WF_MODULES_LIST['ticket']
  let(:module_name) { 'ticket' }

  before(:each) do
    login_admin
    allow_any_instance_of(Helpdesk::Ticket).to receive(:workflow_event).and_return(true)
  end

  before_all do
    @account = Account.find(@account.id).make_current
    ActsAsTenant.current_tenant = @account
    @account.workspaces.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID).make_current

    @account.all_workflows.where(module_id: module_id).destroy_all
    @account.features.workflow.create
  end

  def entity_args
    {}
  end

  def create_schedule_workflow_combination_filter(workspace_id, module_id, args)
    workflow_hash = get_schedule_workflow_combination_filter_hash(workspace_id, module_id, 'ticket', args)
    create_consolidated_workflow(workflow_hash)
  end

  context 'Scheduled Workflow functional tests - Ticket' do
    it 'method - feature_enabled?' do
      executor = Workflow::Scheduled::TicketExecutor.new
      inputs = [Workflow::WfBase.new, nil]
      inputs.each do |input|
        expect(executor.send(:feature_enabled?, input)).to eq(true)
      end
    end
    it 'method - table_name' do
      executor = Workflow::Scheduled::TicketExecutor.new
      inputs = [100, nil]
      inputs.each do |input|
        expect(executor.send(:table_name, input)).to eq('helpdesk_tickets')
      end
    end
    it 'method - evaluate_on_list' do
      executor = Workflow::Scheduled::TicketExecutor.new
      workflow = Workflow::WfBase.new
      inputs = [[Workspace.current, workflow], [Workspace.current, workflow, 0, 10], [Workspace.current, workflow, nil, nil]]
      inputs.each do |input|
        expect(executor.send(:evaluate_on_list, *input)).to be_a(ActiveRecord::Relation)
        expect(executor.send(:evaluate_on_list, *input)).to all(be_a(Helpdesk::Ticket))
      end
    end
    it 'method - data_changed?' do
      executor = Workflow::Scheduled::TicketExecutor.new
      record = create_ticket({ status: Helpdesk::TicketStatus::PENDING, subject: 'test from rspec1' })

      allow_any_instance_of(Workflow::Scheduled::BaseExecutor).to receive(:data_changed?).and_return(true)
      expect(executor.send(:data_changed?, record)).to be true
      # todo
    end
    it 'method - evaluate_on_list_select' do
      executor = Workflow::Scheduled::TicketExecutor.new
      workflow = create_schedule_workflow(Workspace.current.display_id, Workflow::WF_MODULES_LIST[:ticket])
      inputs = [[Workspace.current, workflow, 0, 100]]
      inputs.each do |input|
        expect { executor.send(:evaluate_on_list_select, *input) }.not_to raise_error
      end
      error_inputs = [[Workspace.current, nil, 0, 100]]
      error_inputs.each do |input|
        expect { executor_class.new.send(:evaluate_on_list_select, *input) }.to raise_error
      end
    end
    it 'method - evaluate_on_list_count' do
      executor = Workflow::Scheduled::TicketExecutor.new
      workflow = create_schedule_workflow(Workspace.current.display_id, Workflow::WF_MODULES_LIST[:ticket])
      inputs = [[Workspace.current, workflow]]
      inputs.each do |input|
        expect { executor.send(:evaluate_on_list_count, *input) }.not_to raise_error
      end
      error_inputs = [[Workspace.current, nil], [nil, nil]]
      error_inputs.each do |input|
        expect { executor.send(:evaluate_on_list_count, *input) }.not_to raise_error
      end
    end

    it 'should generate batch query based on ticket created_at and id' do
      test_instance = described_class.new
      table = 'helpdesk_tickets'
      last_processed_created_at = Time.zone.now
      last_processed_id = Faker::Number.number(digits: 4).to_i
      expect(test_instance.safe_send(:batch_query, table, nil, nil)).to eq(nil)
      expected = [
        "(#{table}.created_at < ?) OR (#{table}.created_at = ? AND #{table}.id < ?)",
        last_processed_created_at,
        last_processed_created_at,
        last_processed_id
      ]
      expect(test_instance.safe_send(:batch_query, 'helpdesk_tickets', last_processed_created_at, last_processed_id)).to eq(expected)
    end
  end
  context 'Scheduled Workflow Behavioral tests - module Ticket' do
    it 'Combinational Fields filter' do
      requester1 = add_new_user(@account, { name: "WF combo requester #{SecureRandom.hex(4)}" })
      requester2 = add_new_user(@account, { name: "WF combo other #{SecureRandom.hex(4)}" })
      params = { requester_id: requester1.id }
      params2 = { requester_id: requester2.id }
      ticket1 = create_entity(module_id, params)
      ticket2 = create_entity(module_id, params2)
      workflow = create_schedule_workflow_combination_filter(Workspace.current.display_id, module_id, { requester_name: requester1.reload.name })
      executor_class = initialize_executor(module_id)
      args = { account_id: @account.id, workflow_id: workflow.id }
      executor_class.new.perform(args)

      expect(ticket1.reload.priority).to eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high])
      expect(ticket2.reload.priority).to eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium])
    end
  end

  context 'Intelligent Assignment (IRP) integration' do
    let(:ia_group) { create_group(@account, { name: "IA Test Group #{SecureRandom.hex(4)}", ticket_assign_type: Group::TICKET_ASSIGN_TYPE[:intelligent_assignment] }) }

    before do
      allow(Account).to receive(:current).and_return(@account)
      allow(@account).to receive(:itsm_irp_group_trigger?).and_return(true)
      allow(@account).to receive(:route_iq_enabled?).and_return(true)
    end

    after do
      ia_group&.destroy
    end

    describe '#handle_post_execute_wf_actions' do
      it 'enqueues IA worker when conditions are met' do
        executor = Workflow::Scheduled::TicketExecutor.new
        ticket = create_ticket({}, ia_group)
        performer = @account.system_user_from_cache

        enqueuer = double('IntelligentAssignmentEnqueuer', call: true)
        expect(Workflow::IntelligentAssignmentEnqueuer).to receive(:new)
          .with(entity: ticket, user: performer)
          .and_return(enqueuer)
        expect(enqueuer).to receive(:call)

        executor.send(:handle_post_execute_wf_actions, ticket, performer)
      end

      it 'does not enqueue IA worker when ERM flag is disabled' do
        allow(@account).to receive(:itsm_irp_group_trigger?).and_return(false)

        executor = Workflow::Scheduled::TicketExecutor.new
        ticket = create_ticket({}, ia_group)
        performer = @account.system_user_from_cache

        expect(Workflow::IntelligentAssignmentEnqueuer).not_to receive(:new)

        executor.send(:handle_post_execute_wf_actions, ticket, performer)
      end

      it 'does not enqueue IA worker when route_iq is disabled' do
        allow(@account).to receive(:route_iq_enabled?).and_return(false)

        executor = Workflow::Scheduled::TicketExecutor.new
        ticket = create_ticket({}, ia_group)
        performer = @account.system_user_from_cache

        expect(Workflow::IntelligentAssignmentEnqueuer).not_to receive(:new)

        executor.send(:handle_post_execute_wf_actions, ticket, performer)
      end

      it 'does not enqueue IA worker when group does not have IA enabled' do
        regular_group = create_group(@account, { name: "Regular Group #{SecureRandom.hex(4)}", ticket_assign_type: Group::TICKET_ASSIGN_TYPE[:default] })

        executor = Workflow::Scheduled::TicketExecutor.new
        ticket = create_ticket({}, regular_group)
        performer = @account.system_user_from_cache

        expect(Workflow::IntelligentAssignmentEnqueuer).not_to receive(:new)

        executor.send(:handle_post_execute_wf_actions, ticket, performer)
        regular_group&.destroy
      end
    end

    describe '#ia_enabled_for_entity?' do
      it 'returns true when all conditions are met for a ticket' do
        executor = Workflow::Scheduled::TicketExecutor.new
        ticket = create_ticket({}, ia_group)

        expect(executor.send(:ia_enabled_for_entity?, ticket)).to be true
      end

      it 'returns false when ERM flag is disabled' do
        allow(@account).to receive(:itsm_irp_group_trigger?).and_return(false)

        executor = Workflow::Scheduled::TicketExecutor.new
        ticket = create_ticket({}, ia_group)

        expect(executor.send(:ia_enabled_for_entity?, ticket)).to be false
      end

      it 'returns false when route_iq is disabled' do
        allow(@account).to receive(:route_iq_enabled?).and_return(false)

        executor = Workflow::Scheduled::TicketExecutor.new
        ticket = create_ticket({}, ia_group)

        expect(executor.send(:ia_enabled_for_entity?, ticket)).to be false
      end

      it 'returns false for non-ticket entities' do
        executor = Workflow::Scheduled::TicketExecutor.new
        non_ticket = double('NonTicket')
        allow(non_ticket).to receive(:is_a?).with(Helpdesk::Ticket).and_return(false)

        expect(executor.send(:ia_enabled_for_entity?, non_ticket)).to be false
      end
    end
  end

  context 'wf_associated_journey_hash data cleanup validation' do
    it 'method - execute_wf resets request store data' do
      executor_class = initialize_executor(module_id)
      entity = create_entity(module_id, entity_args)
      RequestStore.store[:wf_associated_journey_hash] = { key: 'value' }
      executor_class.new.send(:execute_wf, entity)
      expect(RequestStore.store[:wf_associated_journey_hash]).to be_empty
    end

    it 'method - execute_wf resets request store data even on error' do
      executor_class = initialize_executor(module_id)
      entity = create_entity(module_id, entity_args)
      RequestStore.store[:wf_associated_journey_hash] = { key: 'value' }
      allow(entity).to receive(:save).and_raise('Test error')
      executor_class.new.send(:execute_wf, entity)
      expect(RequestStore.store[:wf_associated_journey_hash]).to be_empty
    end

    it 'method - perform resets request store data after each entity' do
      executor_class = initialize_executor(module_id)
      workflow = create_schedule_workflow(Workspace.current.display_id, module_id)
      entities = []
      10.times do
        entity = create_entity(module_id, entity_args)
        entities << entity
      end
      entities_relation = Helpdesk::Ticket.where(id: entities.map(&:id))
      allow_any_instance_of(executor_class).to receive(:evaluate_on_list_select).and_return(entities_relation)
      allow_any_instance_of(Workflow::Scheduled::ConditionBuilderMethods).to receive(:filter_query).and_return(nil)
      allow_any_instance_of(executor_class).to receive(:last_processed_id).and_return(nil)
      # Allow all possible RequestStore operations and track wf_associated_journey_hash
      reset_count = 0
      allow(RequestStore.store).to receive(:[]=).with(any_args).and_wrap_original do |m, key, value|
        reset_count += 1 if [:wf_associated_journey_hash].include?(key)
        m.call(key, value)
      end
      executor_class.new.send(:perform, { account_id: @account.id, workflow_id: workflow.id })
      expect(reset_count).to eq(11)
      expect(RequestStore.store[:wf_associated_journey_hash]).to be_empty
    end

    it 'method - perform resets request store data even when entity processing fails' do
      executor_class = initialize_executor(module_id)
      workflow = create_schedule_workflow(Workspace.current.display_id, module_id)
      entities = []
      10.times do
        entity = create_entity(module_id, entity_args)
        allow(entity).to receive(:save).and_raise('Test error')
        entities << entity
      end
      entities_relation = Helpdesk::Ticket.where(id: entities.map(&:id))
      allow_any_instance_of(executor_class).to receive(:evaluate_on_list_select).and_return(entities_relation)
      allow_any_instance_of(Workflow::Scheduled::ConditionBuilderMethods).to receive(:filter_query).and_return(nil)
      allow_any_instance_of(executor_class).to receive(:last_processed_id).and_return(nil)
      # Allow all possible RequestStore operations
      allow(RequestStore.store).to receive(:[]=).with(any_args).and_wrap_original do |m, key, value|
        m.call(key, value)
      end
      RequestStore.store[:wf_associated_journey_hash] = { key: 'value' }
      RequestStore.store[:bulk_tag_update] = true
      executor_class.new.send(:perform, { account_id: @account.id, workflow_id: workflow.id })
      expect(RequestStore.store[:wf_associated_journey_hash]).to be_empty
      expect(RequestStore.store[:bulk_tag_update]).to be false
    end

    it 'method - perform resets request store data when no entities found' do
      executor_class = initialize_executor(module_id)
      workflow = create_schedule_workflow(Workspace.current.display_id, module_id)
      allow_any_instance_of(executor_class).to receive(:evaluate_on_list_select).and_return([])
      entities_relation = Helpdesk::Ticket.where(id: [])
      allow_any_instance_of(executor_class).to receive(:evaluate_on_list_select).and_return(entities_relation)
      RequestStore.store[:wf_associated_journey_hash] = { key: 'value' }
      RequestStore.store[:bulk_tag_update] = true
      executor_class.new.send(:perform, { account_id: @account.id, workflow_id: workflow.id })
      expect(RequestStore.store[:wf_associated_journey_hash]).to be_empty
      expect(RequestStore.store[:bulk_tag_update]).to be false
    end
  end

  private

  def encrypt(data)
    public_key = OpenSSL::PKey::RSA.new(File.read('config/cert/public.pem'))
    Base64.encode64(public_key.public_encrypt(data))
  end
end

RSpec.describe Itil::AppCallbacksController, type: :controller, v2_controller: true do
  before { setup }
  include_examples :ScheduledWorkflowCallback, { module_name: 'ticket' }
end
