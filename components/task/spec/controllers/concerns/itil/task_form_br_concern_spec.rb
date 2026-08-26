# frozen_string_literal: true

require_relative '../../../spec_helper'
require Rails.root.join('spec/support/problem_task_test_helper.rb')
require Rails.root.join('components/task/spec/helpers/task/business_rule_test_helper.rb')
require Rails.root.join('spec/support/ticket_task_test_helper.rb')
require Rails.root.join('components/release/spec/helpers/release/release_task_test_helper.rb')

RSpec.describe Itil::TaskFormBrConcern, type: :controller do
  controller(ApplicationController) do
    include Itil::TaskBusinessRulesConcern
  end

  routes { Task::Engine.routes }

  include TaskHelper
  include TicketHelper
  include Itil::ItilModuleHelper
  include Itil::ReleaseHelper
  include Ticket::TicketTaskTestHelper
  include Release::ReleaseTaskTestHelper
  include BusinessRuleHelper
  include Task::BusinessRuleTestHelper

  before do
    setup
    @agent.make_current
    User.current = @agent
    allow(controller).to receive(:current_user).and_return(@agent)
    allow(controller).to receive(:api_current_user).and_return(@agent)
    allow(controller).to receive(:current_account).and_return(Account.current)
    allow(controller).to receive(:private_api?).and_return(true)
    allow(controller).to receive(:params).and_return(ActionController::Parameters.new({}))
    allow(controller).to receive(:cname).and_return(:task)
    allow(controller).to receive(:controller_name).and_return('tasks')
    allow(controller).to receive(:action_name).and_return(:update_multiple)
  end

  after do
    cleanup_business_rules
  end

  describe '#validate_bulk_tasks_form_br_rules' do
    before do
      ensure_business_rules_enabled
      Account.current.enable_itsm_task_business_rule!
    end

    context 'when items are blank' do
      it 'should return early without validation' do
        controller.instance_variable_set(:@items, [])
        expect(controller).not_to receive(:validate_task_form_br)

        controller.send(:validate_bulk_tasks_form_br_rules)
      end
    end

    context 'when @br_failed_tasks is already present' do
      let(:ticket) { create_ticket }
      let!(:task1) { create_ticket_task(ticket_id: ticket.id, owner_id: @agent.id, skip_validation: true) }

      before do
        controller.instance_variable_set(:@items, [task1])
        controller.instance_variable_set(:@br_failed_tasks, { task1.display_id => {} })
      end

      it 'should return early without validation' do
        expect(controller).not_to receive(:validate_task_form_br)

        controller.send(:validate_bulk_tasks_form_br_rules)
      end
    end

    context 'when items are present' do
      let(:ticket) { create_ticket }
      let!(:task1) { create_ticket_task(ticket_id: ticket.id, owner_id: @agent.id, skip_validation: true) }
      let!(:task2) { create_ticket_task(ticket_id: ticket.id, owner_id: @agent.id, skip_validation: true) }

      before do
        controller.instance_variable_set(:@items, [task1, task2])
        allow(controller).to receive(:bulk_task_params).and_return({ status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed] })
      end

      it 'should validate each task' do
        expect(controller).to receive(:validate_task_form_br).with(task1).and_call_original
        expect(controller).to receive(:validate_task_form_br).with(task2).and_call_original

        controller.send(:validate_bulk_tasks_form_br_rules)
      end

      context 'when BR validation fails for a task' do

        it 'should record failure when result has business_rule_errors' do
          controller.instance_variable_set(:@br_failed_tasks, {})
          result = double('result', success: false, options: { business_rule_errors: [{ error_type: :disabled }] })
          allow(Task::TaskFormBrValidator).to receive(:new).and_return(double(validate: result))

          controller.send(:validate_task_form_br, task1)

          br_failed_tasks = controller.instance_variable_get(:@br_failed_tasks)
          expect(br_failed_tasks).to have_key(task1.display_id)
          expect(br_failed_tasks[task1.display_id]).to eq({})
        end

        it 'should not record failure when result has no business_rule_errors' do
          controller.instance_variable_set(:@br_failed_tasks, {})
          result = double('result', success: false, options: {})
          allow(Task::TaskFormBrValidator).to receive(:new).and_return(double(validate: result))

          controller.send(:validate_task_form_br, task1)

          br_failed_tasks = controller.instance_variable_get(:@br_failed_tasks)
          expect(br_failed_tasks).not_to have_key(task1.display_id)
        end

      end

      context 'when BR validation passes for all tasks' do
        it 'should not record any failures' do
          controller.send(:validate_bulk_tasks_form_br_rules)

          br_failed_tasks = controller.instance_variable_get(:@br_failed_tasks)
          expect(br_failed_tasks).to be_empty
        end
      end
    end

    context 'when task is not BR supported' do
      let(:ticket) { create_ticket }
      let!(:task1) { create_ticket_task(ticket_id: ticket.id, owner_id: @agent.id, skip_validation: true) }
      let!(:task2) { create_ticket_task(ticket_id: ticket.id, owner_id: @agent.id, skip_validation: true) }
      let(:release) { create_release }
      let!(:task3) { create_release_task(release_id: release.id, owner_id: @agent.id) }

      before do
        controller.instance_variable_set(:@items, [task1, task2, task3])
      end

      it 'should skip validation for unsupported tasks' do
        # task3 is not BR supported (Release parent), so TaskFormBrValidator should not be called for it
        expect(Task::TaskFormBrValidator).to receive(:new).with(
          task: task1,
          task_params: anything,
          private_api: anything
        ).and_call_original
        expect(Task::TaskFormBrValidator).to receive(:new).with(
          task: task2,
          task_params: anything,
          private_api: anything
        ).and_call_original
        expect(Task::TaskFormBrValidator).not_to receive(:new).with(
          task: task3,
          task_params: anything,
          private_api: anything
        )

        controller.send(:validate_bulk_tasks_form_br_rules)

        # task3 should not be in @br_failed_tasks since validation was skipped
        br_failed_tasks = controller.instance_variable_get(:@br_failed_tasks)
        expect(br_failed_tasks).not_to have_key(task3.display_id)
      end
    end
  end
end
