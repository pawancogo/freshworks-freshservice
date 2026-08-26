# frozen_string_literal: true

require 'spec_helper'

RSpec.describe 'SLA violation and workflow hooks', type: :unit do
  include TicketHelper
  include Itil::ItilModuleHelper
  include Itil::ChangeHelper
  include Itil::ProblemHelper

  setup :activate_authlogic

  before do
    @account.make_current
    allow(Portal).to receive(:current).and_return(nil)
    allow(Current).to receive(:wf_event_trigger_ids).and_return([1, 2])
    allow(Current).to receive(:wf_process_id).and_return('wf-process')
    Thread.current[:observer_type] = RuleEngine::Performer::SYSTEM_PERFORMER_LIST[:event_workflows]
    allow(LoadBalancedSidekiqWorker).to receive(:enqueue)
  end

  after do
    Thread.current[:observer_type] = nil
  end

  def stub_model_changes(record)
    allow(record).to receive(:model_changes) { record.instance_variable_get(:@model_changes) }
  end

  describe Itil::Change do
    let(:change) { create_change(due_by_date: 1.day.ago, due_by_time: 1.day.ago) }

    before do
      change.change_state.update_column(:closed_at, nil)
      change.update_column(:due_by, 1.minute.ago)
      allow(change).to receive(:trigger_system_workflow_event)
      stub_model_changes(change)
    end

    it 'sets SLA violation, saves state and triggers workflow when requested' do
      change.set_sla_violation_flag(sneaky_save: true, manual_workflow_trigger: true)

      expect(change.instance_variable_get(:@model_changes)).to include(sla_violated: true)
      expect(change.change_state.reload.sla_violated).to be(true)
      expect(change).to have_received(:trigger_system_workflow_event).with(hash_including(:manual_workflow_trigger, :sneaky_save))
    end

    it 'notifies NewRelic when exceptions occur' do
      allow(change.change_state).to receive(:sla_violated=).and_raise(StandardError.new('boom'))
      expect(NewRelic::Agent).to receive(:notice_error)

      change.set_sla_violation_flag
    end

    it 'does not trigger workflow when flag calculation fails but reports error' do
      allow(change.change_state).to receive(:sla_violated=).and_raise(StandardError.new('fail'))
      expect(change).not_to receive(:trigger_system_workflow_event)
      expect(NewRelic::Agent).to receive(:notice_error)

      change.set_sla_violation_flag(manual_workflow_trigger: true)
    end

    it 'skips saving and workflow when sla flag is unchanged' do
      change.change_state.update_column(:sla_violated, false)
      change.update_column(:due_by, 1.day.from_now)
      change.instance_variable_set(:@model_changes, {})

      change.set_sla_violation_flag(sneaky_save: true, manual_workflow_trigger: true)

      expect(change.instance_variable_get(:@model_changes)).to be_blank
      expect(change).not_to have_received(:trigger_system_workflow_event)
    end

    it 'persists cleared violation when sneaky_save but does not set model_changes or trigger workflow' do
      change.change_state.update_column(:sla_violated, true)
      change.update_column(:due_by, 1.day.from_now)
      change.instance_variable_set(:@model_changes, {})

      change.set_sla_violation_flag(sneaky_save: true, manual_workflow_trigger: true)

      expect(change.change_state.reload.sla_violated).to be(false)
      expect(change.instance_variable_get(:@model_changes)).to be_blank
      expect(change).not_to have_received(:trigger_system_workflow_event)
    end

    it 'does not trigger workflow when manual_workflow_trigger is false even if violation is set' do
      change.set_sla_violation_flag(sneaky_save: true, manual_workflow_trigger: false)

      expect(change.instance_variable_get(:@model_changes)).to include(sla_violated: true)
      expect(change.change_state.reload.sla_violated).to be(true)
      expect(change).not_to have_received(:trigger_system_workflow_event)
    end

    it 'does not persist change_state when sneaky_save is false' do
      change.change_state.update_column(:sla_violated, false)

      change.set_sla_violation_flag(sneaky_save: false, manual_workflow_trigger: true)

      expect(change.change_state.sla_violated).to be(true)
      expect(change.change_state.reload.sla_violated).to be(false)
      expect(change).to have_received(:trigger_system_workflow_event)
    end

    it 'calls set_sla_violation_flag from update_change_state when change was violated but is no longer' do
      change.change_state.update_column(:sla_violated, true)
      change.update_column(:due_by, 1.minute.ago)
      allow(change).to receive(:set_sla_violation_flag).and_call_original

      change.update(due_by: 1.day.from_now)

      expect(change).to have_received(:set_sla_violation_flag)
      expect(change.change_state.reload.sla_violated).to be(false)
    end

    it 'does not call set_sla_violation_flag from update_change_state when change_state.sla_violated is false' do
      change.change_state.update_column(:sla_violated, false)
      change.update_column(:due_by, 1.day.from_now)
      allow(change).to receive(:set_sla_violation_flag)

      change.update(subject: 'Updated subject')

      expect(change).not_to have_received(:set_sla_violation_flag)
    end

    it 'does not call set_sla_violation_flag from update_change_state when still violated' do
      change.change_state.update_column(:sla_violated, true)
      change.update_columns(due_by: 1.minute.ago, manual_dueby: true)
      allow(change).to receive(:set_sla_violation_flag)

      change.update(subject: 'Updated subject')

      expect(change).not_to have_received(:set_sla_violation_flag)
      expect(change.change_state.reload.sla_violated).to be(true)
    end
  end

  describe Itil::Problem do
    let(:problem) { create_problem(due_by_date: 2.days.ago, due_by_time: 2.days.ago) }

    before do
      problem.problem_state.update_column(:closed_at, nil)
      problem.update_column(:due_by, 2.minutes.ago)
      allow(problem).to receive(:trigger_system_workflow_event)
      stub_model_changes(problem)
    end

    it 'sets violation flags and triggers workflow when requested' do
      problem.set_sla_violation_flag(sneaky_save: true, manual_workflow_trigger: true)

      expect(problem.instance_variable_get(:@model_changes)).to include(sla_violated: true)
      expect(problem.problem_state.reload.sla_violated).to be(true)
      expect(problem).to have_received(:trigger_system_workflow_event)
    end

    it 'reports errors to NewRelic when failures occur' do
      allow(problem.problem_state).to receive(:sla_violated=).and_raise(StandardError.new('boom'))
      expect(NewRelic::Agent).to receive(:notice_error)

      problem.set_sla_violation_flag
    end

    it 'does not trigger workflow when flag calculation fails but reports error' do
      allow(problem.problem_state).to receive(:sla_violated=).and_raise(StandardError.new('fail'))
      expect(problem).not_to receive(:trigger_system_workflow_event)
      expect(NewRelic::Agent).to receive(:notice_error)

      problem.set_sla_violation_flag(manual_workflow_trigger: true)
    end

    it 'skips save and workflow when sla flag unchanged' do
      problem.problem_state.update_column(:sla_violated, false)
      problem.update_column(:due_by, 1.day.from_now)
      problem.instance_variable_set(:@model_changes, {})

      problem.set_sla_violation_flag(sneaky_save: true, manual_workflow_trigger: true)

      expect(problem.instance_variable_get(:@model_changes)).to be_blank
      expect(problem).not_to have_received(:trigger_system_workflow_event)
    end

    it 'persists cleared violation when sneaky_save but does not set model_changes or trigger workflow' do
      problem.problem_state.update_column(:sla_violated, true)
      problem.update_column(:due_by, 1.day.from_now)
      problem.instance_variable_set(:@model_changes, {})

      problem.set_sla_violation_flag(sneaky_save: true, manual_workflow_trigger: true)

      expect(problem.problem_state.reload.sla_violated).to be(false)
      expect(problem.instance_variable_get(:@model_changes)).to be_blank
      expect(problem).not_to have_received(:trigger_system_workflow_event)
    end

    it 'does not trigger workflow when manual_workflow_trigger is false even if violation is set' do
      problem.set_sla_violation_flag(sneaky_save: true, manual_workflow_trigger: false)

      expect(problem.instance_variable_get(:@model_changes)).to include(sla_violated: true)
      expect(problem.problem_state.reload.sla_violated).to be(true)
      expect(problem).not_to have_received(:trigger_system_workflow_event)
    end

    it 'does not persist problem_state when sneaky_save is false' do
      problem.problem_state.update_column(:sla_violated, false)

      problem.set_sla_violation_flag(sneaky_save: false, manual_workflow_trigger: true)

      expect(problem.problem_state.sla_violated).to be(true)
      expect(problem.problem_state.reload.sla_violated).to be(false)
      expect(problem).to have_received(:trigger_system_workflow_event)
    end

    it 'calls set_sla_violation_flag from update_problem_state when problem was violated but is no longer' do
      problem.problem_state.update_column(:sla_violated, true)
      problem.update_column(:due_by, 2.minutes.ago)
      allow(problem).to receive(:set_sla_violation_flag).and_call_original

      problem.update(due_by: 1.day.from_now)

      expect(problem).to have_received(:set_sla_violation_flag)
      expect(problem.problem_state.reload.sla_violated).to be(false)
    end

    it 'does not call set_sla_violation_flag from update_problem_state when problem_state.sla_violated is false' do
      problem.problem_state.update_column(:sla_violated, false)
      problem.update_column(:due_by, 1.day.from_now)
      allow(problem).to receive(:set_sla_violation_flag)

      problem.update(subject: 'Updated subject')

      expect(problem).not_to have_received(:set_sla_violation_flag)
    end

    it 'does not call set_sla_violation_flag from update_problem_state when still violated' do
      problem.problem_state.update_column(:sla_violated, true)
      problem.update_columns(due_by: 2.minutes.ago, manual_dueby: true)
      allow(problem).to receive(:set_sla_violation_flag)

      problem.update(subject: 'Updated subject')

      expect(problem).not_to have_received(:set_sla_violation_flag)
      expect(problem.problem_state.reload.sla_violated).to be(true)
    end
  end

  describe Itil::ItTask do
    let(:ticket) { create_ticket }
    let(:task) { create_itil_task(taskable_id: ticket.id, taskable_type: 'Helpdesk::Ticket', due_date: 5.days.ago) }

    before do
      # Avoid S3/form backup when creating or saving tasks (form fields load can trigger S3 get_object)
      allow_any_instance_of(Itil::ItTaskForm).to receive(:fields).and_return([])
    end

    before do
      task.update_column(:due_date, 5.minutes.ago)
      task.update_column(:closed_at, nil)
      allow(task).to receive(:trigger_system_workflow_event)
      stub_model_changes(task)
    end

    it 'tracks OLA violations and triggers workflow hooks' do
      task.set_ola_violation_flag(sneaky_save: true, manual_workflow_trigger: true)

      expect(task.instance_variable_get(:@model_changes)).to include(ola_violated: true)
      expect(task.task_state.reload.ola_violated).to be(true)
      expect(task).to have_received(:trigger_system_workflow_event)
    end

    it 'notifies NewRelic when an exception is raised' do
      allow(task.task_state).to receive(:ola_violated=).and_raise(StandardError.new('boom'))
      expect(NewRelic::Agent).to receive(:notice_error)

      task.set_ola_violation_flag
    end

    it 'does not trigger workflow when OLA flag calculation fails but reports error' do
      allow(task.task_state).to receive(:ola_violated=).and_raise(StandardError.new('fail'))
      expect(task).not_to receive(:trigger_system_workflow_event)
      expect(NewRelic::Agent).to receive(:notice_error)

      task.set_ola_violation_flag(manual_workflow_trigger: true)
    end

    it 'skips save and workflow when OLA flag unchanged' do
      task.task_state.update_column(:ola_violated, false)
      task.update_column(:due_date, 1.day.from_now)
      task.instance_variable_set(:@model_changes, {})

      task.set_ola_violation_flag(sneaky_save: true, manual_workflow_trigger: true)

      expect(task.instance_variable_get(:@model_changes)).to be_blank
      expect(task).not_to have_received(:trigger_system_workflow_event)
    end
  end

  describe Helpdesk::Ticket do
    let(:ticket) { create_ticket }

    before do
      ticket.update_column(:frDueBy, 1.hour.ago)
      ticket.update_column(:due_by, 30.minutes.ago)
      ticket.ticket_states&.update_columns(first_response_time: nil, resolved_at: nil)
      allow(ticket).to receive(:trigger_system_workflow_event)
      stub_model_changes(ticket)
    end

    it 'sets both FR and resolution SLA flags and triggers workflow when changed' do
      ticket.set_sla_violation_flags(sneaky_save: true, manual_workflow_trigger: true)

      expect(ticket.instance_variable_get(:@model_changes)).to include(:fr_response_sla_violated, :sla_violated)
      expect(ticket.ticket_states.reload.fr_response_sla_violated).to be(true)
      expect(ticket.ticket_states.reload.sla_violated).to be(true)
      expect(ticket).to have_received(:trigger_system_workflow_event)
    end

    it 'does not persist or trigger when due_by values are absent' do
      ticket.update_column(:frDueBy, nil)
      ticket.update_column(:due_by, nil)
      ticket.instance_variable_set(:@model_changes, {})

      ticket.set_sla_violation_flags(sneaky_save: true, manual_workflow_trigger: true)

      expect(ticket.instance_variable_get(:@model_changes)).to be_blank
      expect(ticket).not_to have_received(:trigger_system_workflow_event)
    end

    it 'skips sneaky_save and trigger when flags unchanged' do
      ticket.update_column(:frDueBy, 1.day.from_now)
      ticket.update_column(:due_by, 1.day.from_now)
      ticket.instance_variable_set(:@model_changes, {})

      ticket.set_sla_violation_flags(sneaky_save: true, manual_workflow_trigger: true)

      expect(ticket.instance_variable_get(:@model_changes)).to be_blank
      expect(ticket).not_to have_received(:trigger_system_workflow_event)
    end

    it 'reports errors to NewRelic when flag calculation raises' do
      allow(ticket).to receive(:set_fr_response_sla_violated_flag).and_raise(StandardError.new('boom'))
      expect(NewRelic::Agent).to receive(:notice_error)

      ticket.set_sla_violation_flags(sneaky_save: true, manual_workflow_trigger: true)
    end

    it 'clears sla_violated from update_ticket_states when ticket was violated but is no longer' do
      ticket.update_column(:due_by, 1.day.from_now)
      ticket.ticket_states.update_column(:sla_violated, true)
      ticket.instance_variable_set(:@model_changes, { subject: [ticket.subject, 'Updated subject'] })

      ticket.send(:update_ticket_states)

      expect(ticket.ticket_states.reload.sla_violated).to be(false)
    end

    it 'does not clear sla_violated from update_ticket_states when ticket_states.sla_violated is false' do
      ticket.ticket_states.update_column(:sla_violated, false)
      ticket.update_column(:due_by, 1.day.from_now)
      ticket.instance_variable_set(:@model_changes, { subject: [ticket.subject, 'Updated subject'] })

      ticket.send(:update_ticket_states)

      expect(ticket.ticket_states.reload.sla_violated).to be(false)
    end

    it 'does not clear sla_violated from update_ticket_states when ticket_states.sla_violated is false even if resolution is violated' do
      ticket.ticket_states.update_column(:sla_violated, false)
      ticket.update_column(:due_by, 30.minutes.ago)
      ticket.instance_variable_set(:@model_changes, { subject: [ticket.subject, 'Updated subject'] })

      ticket.send(:update_ticket_states)

      expect(ticket.ticket_states.reload.sla_violated).to be(false)
    end

    it 'does not clear sla_violated from update_ticket_states when still violated' do
      ticket.update_column(:due_by, 30.minutes.ago)
      ticket.ticket_states.update_column(:sla_violated, true)
      ticket.instance_variable_set(:@model_changes, { subject: [ticket.subject, 'Updated subject'] })

      ticket.send(:update_ticket_states)

      expect(ticket.ticket_states.reload.sla_violated).to be(true)
    end
  end

  describe Sla::Executor do
    let(:change) { create_change }
    let(:executor) { described_class.new(current_tenant: @account, options: { module_type: :change }) }

    before do
      allow_any_instance_of(described_class).to receive(:set_agent_group_list)
      allow(change).to receive(:set_sla_violation_flag)
      allow(executor).to receive(:entity_public_service).and_wrap_original do |method|
        service = method.call
        allow(service).to receive(:entities_enumerator_for_violation_flags).and_return([change])
        service
      end
    end

    it 'passes workflow options while updating violation flags when system events enabled' do
      allow(@account).to receive(:er_system_events?).and_return(true)

      executor.update_sla_violation_flags

      expect(change).to have_received(:set_sla_violation_flag).with(hash_including(manual_workflow_trigger: true, current_transaction: 'update', sneaky_save: true))
    end

    it 'calls set_sla_violation_flag with manual_workflow_trigger false when system events disabled' do
      allow(@account).to receive(:er_system_events?).and_return(false)
      expect(change).to receive(:set_sla_violation_flag).with(hash_including(manual_workflow_trigger: false, current_transaction: 'update', sneaky_save: true))

      executor.update_sla_violation_flags
    end
  end

  describe Change::Public::SlaService do
    let(:service) { described_class.new(current_tenant: @account) }

    it 'queries recent changes for violation flags' do
      change = create_change
      change.update_column(:updated_at, 1.hour.ago)

      results = []
      service.entities_enumerator_for_violation_flags.each { |c| results << c }

      expect(results).to include(change)
    end
  end

  describe Problem::Public::SlaService do
    let(:service) { described_class.new(current_tenant: @account) }

    it 'queries recent problems for violation flags' do
      problem = create_problem
      problem.update_column(:updated_at, 1.hour.ago)

      results = []
      service.entities_enumerator_for_violation_flags.each { |p| results << p }

      expect(results).to include(problem)
    end
  end

  describe Admin::SlaWorker do
    let(:workspace) { @account.workspaces.visible.first }
    let(:worker) { described_class.new }
    let(:args) { { parent_jid: 'jid', module_type: :change } }

    before do
      allow(RecurringJobsStatus).to receive(:update_running)
      allow(worker).to receive(:call_executor)
      allow(worker).to receive(:call_sla_violation_executor)
    end

    it 'delegates execution and violation updates per workspace when system events enabled' do
      allow(@account).to receive(:er_system_events_computation?).and_return(true)

      worker.perform(args)

      expect(worker).to have_received(:call_executor).at_least(:once)
      expect(worker).to have_received(:call_sla_violation_executor).at_least(:once)
    end

    it 'calls call_executor but not call_sla_violation_executor when both system event flags are disabled' do
      allow(@account).to receive(:er_system_events_computation?).and_return(false)
      allow(@account).to receive(:er_system_events?).and_return(false)
      expect(worker).to receive(:call_executor).at_least(:once)
      expect(worker).not_to receive(:call_sla_violation_executor)

      worker.perform(args)
    end

    it 'delegates violation updates when only er_system_events is enabled' do
      allow(@account).to receive(:er_system_events_computation?).and_return(false)
      allow(@account).to receive(:er_system_events?).and_return(true)

      worker.perform(args)

      expect(worker).to have_received(:call_executor).at_least(:once)
      expect(worker).to have_received(:call_sla_violation_executor).at_least(:once)
    end

    context '#call_sla_violation_executor' do
      let(:test_worker) { described_class.new }

      it 'should call Sla::Executor.update_sla_violation_flags if module_type is change' do
        executor = double('Sla::Executor')
        expect(Sla::Executor).to receive(:new).with(current_tenant: workspace, options: hash_including(module_type: :change)).and_return(executor)
        expect(executor).to receive(:update_sla_violation_flags)
        test_worker.send(:call_sla_violation_executor, workspace, { account_id: @account.id, module_type: :change })
      end

      it 'should call Sla::Executor.update_sla_violation_flags if module_type is problem' do
        executor = double('Sla::Executor')
        expect(Sla::Executor).to receive(:new).with(current_tenant: workspace, options: hash_including(module_type: :problem)).and_return(executor)
        expect(executor).to receive(:update_sla_violation_flags)
        test_worker.send(:call_sla_violation_executor, workspace, { account_id: @account.id, module_type: :problem })
      end

      it 'should call update_ticket_sla_violation_flags if module_type is ticket' do
        expect(test_worker).to receive(:update_ticket_sla_violation_flags).with(workspace).and_return(true)
        test_worker.send(:call_sla_violation_executor, workspace, { account_id: @account.id, module_type: :ticket })
      end

      it 'should call update_ticket_sla_violation_flags if module_type is nil' do
        expect(test_worker).to receive(:update_ticket_sla_violation_flags).with(workspace).and_return(true)
        test_worker.send(:call_sla_violation_executor, workspace, { account_id: @account.id })
      end
    end

    context '#update_ticket_sla_violation_flags' do
      let(:test_worker) { described_class.new }
      let(:test_ticket) { create_ticket(workspace_id: workspace.display_id) }

      before do
        test_ticket.update_column(:updated_at, 1.month.ago)
        test_ticket.update_column(:frDueBy, 1.hour.ago)
        test_ticket.update_column(:due_by, 30.minutes.ago)
      end

      it 'calls set_sla_violation_flags on tickets with correct options' do
        allow(@account).to receive(:er_system_events?).and_return(true)
        # Stub the workspace tickets query to return only our test ticket
        tickets_relation = double('tickets_relation')
        allow(workspace).to receive(:tickets).and_return(tickets_relation)
        allow(tickets_relation).to receive(:visible).and_return(tickets_relation)
        allow(tickets_relation).to receive(:updated_in).with(anything).and_return(tickets_relation)
        allow(tickets_relation).to receive(:select).with(anything).and_return(tickets_relation)
        allow(tickets_relation).to receive(:joins).with(:ticket_states).and_return(tickets_relation)
        allow(tickets_relation).to receive(:where).and_return(tickets_relation)
        allow(tickets_relation).to receive(:preload).with(:ticket_states).and_return(tickets_relation)
        allow(tickets_relation).to receive(:readonly).with(false).and_return(tickets_relation)
        allow(tickets_relation).to receive(:find_in_batches).with(batch_size: 300).and_yield([test_ticket])
        allow(Sharding).to receive(:run_on_primary).and_yield
        expect(test_ticket).to receive(:set_sla_violation_flags).with(hash_including(manual_workflow_trigger: true, current_transaction: 'update', sneaky_save: true))
        test_worker.send(:update_ticket_sla_violation_flags, workspace)
      end

      it 'calls set_sla_violation_flags with manual_workflow_trigger false when system events disabled' do
        allow(@account).to receive(:er_system_events?).and_return(false)
        # Stub the workspace tickets query to return only our test ticket
        tickets_relation = double('tickets_relation')
        allow(workspace).to receive(:tickets).and_return(tickets_relation)
        allow(tickets_relation).to receive(:visible).and_return(tickets_relation)
        allow(tickets_relation).to receive(:updated_in).with(anything).and_return(tickets_relation)
        allow(tickets_relation).to receive(:select).with(anything).and_return(tickets_relation)
        allow(tickets_relation).to receive(:joins).with(:ticket_states).and_return(tickets_relation)
        allow(tickets_relation).to receive(:where).and_return(tickets_relation)
        allow(tickets_relation).to receive(:preload).with(:ticket_states).and_return(tickets_relation)
        allow(tickets_relation).to receive(:readonly).with(false).and_return(tickets_relation)
        allow(tickets_relation).to receive(:find_in_batches).with(batch_size: 300).and_yield([test_ticket])
        allow(Sharding).to receive(:run_on_primary).and_yield
        expect(test_ticket).to receive(:set_sla_violation_flags).with(hash_including(manual_workflow_trigger: false, current_transaction: 'update', sneaky_save: true))
        test_worker.send(:update_ticket_sla_violation_flags, workspace)
      end
    end
  end

  describe Admin::OlaWorker do
    let(:workspace) { @account.workspaces.visible.first }
    let(:worker) { described_class.new }
    let(:args) { { parent_jid: 'jid' } }

    before do
      allow(worker).to receive(:process_ola_escalations)
      allow(worker).to receive(:update_task_ola_violation_flags)
    end

    it 'returns early when both system event flags are disabled' do
      allow(@account).to receive(:er_system_events_computation?).and_return(false)
      allow(@account).to receive(:er_system_events?).and_return(false)
      expect(worker).not_to receive(:update_task_ola_violation_flags)

      worker.perform(args)
    end

    it 'invokes violation updates when only er_system_events is enabled' do
      allow(@account).to receive(:er_system_events_computation?).and_return(false)
      allow(@account).to receive(:er_system_events?).and_return(true)

      worker.perform(args)

      expect(worker).to have_received(:process_ola_escalations).at_least(:once)
      expect(worker).to have_received(:update_task_ola_violation_flags).at_least(:once)
    end

    it 'invokes executor when system events enabled' do
      allow(@account).to receive(:er_system_events_computation?).and_return(true)

      worker.perform(args)

      expect(worker).to have_received(:process_ola_escalations).at_least(:once)
      expect(worker).to have_received(:update_task_ola_violation_flags).at_least(:once)
    end
  end

  describe Va::Observer::Util do
    let(:dummy_class) do
      Class.new do
        include Va::Observer::Util
        attr_accessor :id, :account_id, :model_changes

        def initialize(account_id)
          @id = 55
          @account_id = account_id
          @model_changes = { sla_violated: true }
        end
      end
    end

    let(:dummy) { dummy_class.new(@account.id) }

    before do
      allow(dummy).to receive(:system_trigger?).and_return(false)
      allow(LoadBalancedSidekiqWorker).to receive(:enqueue)
    end

    it 'enqueues workflow execution with tenant and portal data' do
      dummy.send(:trigger_system_workflow_event, current_transaction: :update)

      expect(LoadBalancedSidekiqWorker).to have_received(:enqueue).with(
        Workflow::ProcessExecution,
        hash_including(
          current_events: dummy.model_changes,
          mod_id: dummy.id,
          mod_class: dummy.class.name,
          account_id: @account.id,
          portal_id: nil,
          system_event: true
        )
      )
    end
  end

  describe Va::TaskWfAutomationDefinition do
    let(:object) { Object.new.extend(described_class) }

    before do
      allow(object).to receive(:t).and_return('label')
      allow(object).to receive(:any).and_return(:any)
      allow(object).to receive(:any_status).and_return(:any_status)
      allow(object).to receive(:workspace_choices).and_return([])
      allow(object).to receive(:any_group).and_return(:any_group)
      allow(object).to receive(:none).and_return(:none)
      allow(object).to receive(:groups).and_return([])
      allow(object).to receive(:workspace_agents).and_return([])
      allow(object).to receive(:task_parent_entity).and_return(:ticket)
      allow(object).to receive(:fetch_config).and_return(nil)
      allow(Task::Status).to receive(:status_options).and_return([])
    end

    it 'includes ola_violated event in system events when system events are enabled' do
      system_events = object.send(:task_system_events_def)
      expect(system_events).to include(hash_including(name: :ola_violated, domtype: :label, choices: nil, type: 0))
    end
  end
end
