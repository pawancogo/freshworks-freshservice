# frozen_string_literal: true

require_relative '../spec_helper'

RSpec.describe Admin::OlaWorker do
  include TicketHelper
  include Itil::ItilModuleHelper

  setup :activate_authlogic

  let(:active_job) { instance_double('RecurringJobsStatus') }
  let(:workspace) { @account.workspaces.first }

  before(:each) do
    log_in(@agent)
    @account.make_current
  end

  describe 'RecurringJobsStatus' do

    it 'updates the running job status' do
      job_id = '1234567890'
      allow(RecurringJobsStatus).to receive(:update_running).with(account_id: @account.id, job_type: :ola, job_id: job_id).and_return(active_job)
      # allow(active_job).to receive(:destroy)
      Admin::OlaWorker.new.perform({account_id: @account.id, parent_jid: job_id})
      expect(RecurringJobsStatus).to have_received(:update_running).with(account_id: @account.id, job_type: :ola, job_id: job_id)
    end

    context 'when an ola_policies are present' do
      before do
        allow(active_job).to receive(:destroy)
      end

      it 'destroy does not happen if active_job is not present' do
        job_id = '1234567890'
        allow(RecurringJobsStatus).to receive(:update_running).with(account_id: @account.id, job_type: :ola, job_id: job_id).and_return(nil)
        Admin::OlaWorker.new.perform({'account_id' => @account.id, parent_jid: job_id})
        expect(active_job).not_to have_received(:destroy)
      end
    end
  end

  describe 'system events gating' do
    let(:worker) { Admin::OlaWorker.new }

    before do
      allow(worker).to receive(:process_ola_escalations)
      allow(worker).to receive(:update_task_ola_violation_flags)
      allow(RecurringJobsStatus).to receive(:update_running)
    end

    it 'returns early when both system event flags are disabled' do
      allow(@account).to receive(:er_system_events_computation?).and_return(false)
      allow(@account).to receive(:er_system_events?).and_return(false)
      expect(worker).not_to receive(:update_task_ola_violation_flags)

      worker.perform(parent_jid: 'jid')
    end

    it 'invokes violation updates when only er_system_events is enabled' do
      allow(@account).to receive(:er_system_events_computation?).and_return(false)
      allow(@account).to receive(:er_system_events?).and_return(true)

      worker.perform(parent_jid: 'jid')

      expect(worker).to have_received(:process_ola_escalations).at_least(:once)
      expect(worker).to have_received(:update_task_ola_violation_flags).at_least(:once)
    end

    it 'invokes executor when system events enabled' do
      allow(@account).to receive(:er_system_events?).and_return(true)
      allow(@account).to receive(:er_system_events_computation?).and_return(true)

      worker.perform(parent_jid: 'jid')

      expect(worker).to have_received(:process_ola_escalations).at_least(:once)
      expect(worker).to have_received(:update_task_ola_violation_flags).at_least(:once)
    end
  end

  describe '#update_task_ola_violation_flags' do
    let(:worker) { Admin::OlaWorker.new }
    let(:workspace) { @workspace }
    let(:ticket) { @ticket }
    let(:task) { @task }

    before do
      allow(@account).to receive(:er_system_events?).and_return(true)
      allow_any_instance_of(Itil::ItTaskForm).to receive(:fields).and_return([])
      ensure_task_forms_with_default_status
      @workspace = @account.workspaces.visible.first || @account.workspaces.first
      @ticket = create_ticket(workspace_id: @workspace.display_id)
      @task = create_itil_task(
        taskable_id: @ticket.id,
        taskable_type: 'Helpdesk::Ticket',
        due_date: 1.day.ago,
        status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open]
      )
      @task.update_columns(updated_at: 1.month.ago, workspace_id: @workspace.display_id, due_date: 1.day.ago)
      @task.task_state&.update_column(:ola_violated, false)
      allow(Sharding).to receive(:run_on_primary).and_yield
    end

    def ensure_task_forms_with_default_status
      @account.make_current
      %i[ticket problem change release].each do |mod|
        form = @account.safe_send("#{mod}_task_form")
        status_field = form&.active_fields&.detect { |fld| fld.name == 'status' && !fld.custom }
        next if status_field&.choices.present?

        form&.destroy
        it_task_form = @account.safe_send("build_#{mod}_task_form", name: "#{mod.to_s.titleize} Task Form".freeze, fields: FormService::ItTaskFields.get_default_fields)
        it_task_form&.save!
        @account.clear_task_fields_from_cache(mod)
      end
    end

    it 'calls update_task_ola_violation_flags and sets ola violation flag on overdue tasks' do
      expect(task.task_state.reload.ola_violated).to be(false)
      worker.send(:update_task_ola_violation_flags, workspace)
      expect(task.task_state.reload.ola_violated).to be(true)
    end

    it 'sets flag with manual_workflow_trigger false when system events disabled' do
      allow(@account).to receive(:er_system_events?).and_return(false)
      expect(task.task_state.reload.ola_violated).to be(false)
      worker.send(:update_task_ola_violation_flags, workspace)
      expect(task.task_state.reload.ola_violated).to be(true)
    end
  end

  describe 'Itil::ItTask set_ola_violation_flag and save_task_state' do
    def stub_model_changes(record)
      allow(record).to receive(:model_changes) { record.instance_variable_get(:@model_changes) }
    end

    let(:ticket) { create_ticket }
    let(:task) do
      task = create_itil_task(
        taskable_id: ticket.id,
        taskable_type: 'Helpdesk::Ticket',
        due_date: 5.days.ago
      )
      task.update_column(:closed_at, nil)
      task
    end

    before do
      allow_any_instance_of(Itil::ItTaskForm).to receive(:fields).and_return([])
      allow(task).to receive(:trigger_system_workflow_event)
      stub_model_changes(task)
    end

    # set_ola_violation_flag (lines 723–741)
    describe '#set_ola_violation_flag' do
      before do
        task.update_column(:due_date, 5.minutes.ago)
      end

      it 'sets ola_violated, persists with sneaky_save and triggers workflow when manual_workflow_trigger' do
        task.set_ola_violation_flag(sneaky_save: true, manual_workflow_trigger: true)

        expect(task.instance_variable_get(:@model_changes)).to include(ola_violated: true)
        expect(task.task_state.reload.ola_violated).to be(true)
        expect(task).to have_received(:trigger_system_workflow_event)
      end

      it 'persists cleared violation with sneaky_save but does not set model_changes or trigger workflow' do
        task.task_state.update_column(:ola_violated, true)
        task.update_column(:due_date, 1.day.from_now)
        task.instance_variable_set(:@model_changes, {})

        task.set_ola_violation_flag(sneaky_save: true, manual_workflow_trigger: true)

        expect(task.task_state.reload.ola_violated).to be(false)
        expect(task.instance_variable_get(:@model_changes)).to be_blank
        expect(task).not_to have_received(:trigger_system_workflow_event)
      end

      it 'skips save and workflow when OLA flag unchanged' do
        task.task_state.update_column(:ola_violated, false)
        task.update_column(:due_date, 1.day.from_now)
        task.instance_variable_set(:@model_changes, {})

        task.set_ola_violation_flag(sneaky_save: true, manual_workflow_trigger: true)

        expect(task.instance_variable_get(:@model_changes)).to be_blank
        expect(task).not_to have_received(:trigger_system_workflow_event)
      end

      it 'does not trigger workflow when manual_workflow_trigger is false' do
        task.set_ola_violation_flag(sneaky_save: true, manual_workflow_trigger: false)

        expect(task.instance_variable_get(:@model_changes)).to include(ola_violated: true)
        expect(task.task_state.reload.ola_violated).to be(true)
        expect(task).not_to have_received(:trigger_system_workflow_event)
      end

      it 'does not persist when sneaky_save is false' do
        task.task_state.update_column(:ola_violated, false)

        task.set_ola_violation_flag(sneaky_save: false, manual_workflow_trigger: true)

        expect(task.task_state.ola_violated).to be(true)
        expect(task.task_state.reload.ola_violated).to be(false)
      end

      it 'reports errors to NewRelic when flag calculation raises' do
        allow(task.task_state).to receive(:ola_violated=).and_raise(StandardError.new('boom'))
        expect(NewRelic::Agent).to receive(:notice_error)

        task.set_ola_violation_flag
      end
    end

    describe '#save_task_state' do
      it 'clears ola_violated when task was violated but is no longer (then branch)' do
        task.update_column(:due_date, 1.day.from_now)
        task.task_state.update_column(:ola_violated, true)

        task.send(:save_task_state)

        expect(task.task_state.reload.ola_violated).to be(false)
      end

      it 'does not clear ola_violated when task_state.ola_violated is false (else branch)' do
        task.task_state.update_column(:ola_violated, false)
        task.update_column(:due_date, 1.day.from_now)

        task.send(:save_task_state)

        expect(task.task_state.reload.ola_violated).to be(false)
      end

      it 'does not clear ola_violated when still violated (else branch)' do
        task.update_column(:due_date, 30.minutes.ago)
        task.task_state.update_column(:ola_violated, true)

        task.send(:save_task_state)

        expect(task.task_state.reload.ola_violated).to be(true)
      end
    end
  end
end
